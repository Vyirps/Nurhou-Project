class_name BackgroundController
extends Control

@export var scroll_speed := 120.0     # pixels per second, change it any time
@export var fade_time := 0.5
@export var area_size := Vector2(768, 1792)

@onready var bg1: TextureRect = $StageBG1
@onready var bg2: TextureRect = $StageBG2
@onready var spell_bg: TextureRect = $SpellCardBG

var _offset := 0.0
var _fade_tween: Tween
var _boss_phase: BossPhase

func _ready() -> void:
	custom_minimum_size = area_size
	size = area_size
	clip_contents = true
	for bg in [bg1, bg2, spell_bg]:
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fit()
	resized.connect(_fit)
	spell_bg.modulate.a = 0.0
	spell_bg.hide()
	set_process(false)

func _fit() -> void:
	for bg in [bg1, bg2, spell_bg]:
		bg.size = size
	_layout()

# ---------- stage background ----------

func start_stage(texture: Texture2D = null, speed := -1.0) -> void:
	if texture:
		bg1.texture = texture
		bg2.texture = texture
	if speed >= 0.0:
		scroll_speed = speed
	_offset = 0.0
	_layout()
	show()
	set_process(true)

func stop_stage() -> void:
	set_process(false)

func _process(delta: float) -> void:
	_offset = fposmod(_offset + scroll_speed * delta, size.y)
	_layout()

func _layout() -> void:
	bg1.position.y = _offset
	bg2.position.y = _offset - size.y        # always sits just above bg1

# ---------- spell card background ----------

func show_spell_card(sc: SCHealthPhase) -> void:
	if sc.spell_card_bg == null:
		return                                # no background, so don't run
	spell_bg.texture = sc.spell_card_bg
	spell_bg.show()
	_fade(1.0)

func hide_spell_card() -> void:
	if not spell_bg.visible:
		return
	_fade(0.0)
	_fade_tween.tween_callback(spell_bg.hide)

func _fade(to: float) -> void:
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(spell_bg, "modulate:a", to, fade_time)

# ---------- boss binding ----------

func bind_boss(phase: BossPhase) -> void:
	unbind_boss()
	_boss_phase = phase
	phase.spell_card_started.connect(show_spell_card)
	phase.spell_card_ended.connect(hide_spell_card)

func unbind_boss() -> void:
	if _boss_phase and is_instance_valid(_boss_phase):
		_boss_phase.spell_card_started.disconnect(show_spell_card)
		_boss_phase.spell_card_ended.disconnect(hide_spell_card)
	_boss_phase = null
	hide_spell_card()
