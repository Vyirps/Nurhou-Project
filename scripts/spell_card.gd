class_name SpellCard
extends Control

const SLIDE_TIME := 0.8
const DROP_TIME := 1.0
const FADE_TIME := 0.8

const PLAYER_START := Vector2(-300, 192)
const PLAYER_END := Vector2(40, 192)
const PLAYER_PANEL_START := Vector2(4, 400)
const PLAYER_PANEL_DROP := Vector2(4, 650)

const BOSS_START := Vector2(780, 192)
const BOSS_END := Vector2(472, 192)
const BOSS_PANEL_START := Vector2(-86, 400)
const BOSS_PANEL_DROP := Vector2(-86, -150)

@onready var sc_player: Control = $SCPlayer
@onready var player_image: TextureRect = $SCPlayer/SCPlayerImage
@onready var player_panel: Panel = $SCPlayer/Panel
@onready var player_label: Label = $SCPlayer/Panel/SCPlayerLabel
	
@onready var sc_boss: Control = $SCBoss
@onready var boss_image: TextureRect = $SCBoss/SCBossImage
@onready var boss_panel: Panel = $SCBoss/Panel
@onready var boss_label: Label = $SCBoss/Panel/SCBossLabel

var _player_tween: Tween
var _boss_tween: Tween

const PLAYER_IMAGE_OFFSET := Vector2(-10, 20)
const BOSS_IMAGE_OFFSET := Vector2(-110, 20)

func _ready() -> void:
	sc_player.hide()
	sc_boss.hide()
	pass

# ---------- player ----------

func show_player(image: Texture2D, title: String) -> void:
	_kill(_player_tween)
	player_image.texture = image
	player_label.text = title

	# reset
	player_image.modulate.a = 1.0
	player_panel.modulate.a = 1.0
	player_panel.position = PLAYER_PANEL_START
	sc_player.position = PLAYER_START
	player_image.position = PLAYER_IMAGE_OFFSET
	player_image.scale = Vector2(1.5, 1.5)
	player_image.pivot_offset = player_image.size / 2.0
	sc_player.show()

	var t := _new_tween()
	t.tween_property(sc_player, "position", PLAYER_END, SLIDE_TIME)                  # 1
	t.tween_interval(2.0)
	t.tween_property(player_panel, "position", PLAYER_PANEL_DROP, DROP_TIME)         # 2
	t.parallel().tween_property(player_image, "modulate:a", 0.0, FADE_TIME)
	t.parallel().tween_property(player_image, "scale", Vector2(5.0, 5.0), 2.0)
	t.tween_interval(3.0)
	t.tween_property(player_panel, "modulate:a", 0.0, FADE_TIME)
	t.tween_callback(sc_player.hide)
	
	_player_tween = t

# ---------- boss ----------

func show_boss(sc: SCHealthPhase) -> void:
	_kill(_boss_tween)
	boss_image.texture = sc.spell_card_image
	boss_label.text = sc.spell_card_name

	boss_image.modulate.a = 1.0
	boss_panel.modulate.a = 1.0
	boss_panel.position = BOSS_PANEL_START
	boss_image.scale = Vector2(1.3, 1.3)
	boss_image.position = BOSS_IMAGE_OFFSET
	boss_image.pivot_offset = boss_image.size / 2.0
	sc_boss.position = BOSS_START
	sc_boss.show()

	var t := _new_tween()
	t.tween_property(sc_boss, "position", BOSS_END, SLIDE_TIME)                      # 1
	t.tween_interval(1.0)
	t.tween_property(boss_panel, "position", BOSS_PANEL_DROP, DROP_TIME)             # 2
	t.parallel().tween_property(boss_image, "modulate:a", 0.0, FADE_TIME)
	t.parallel().tween_property(boss_image, "scale", Vector2(5.0, 5.0), 2.0)
	_boss_tween = t                                                                  # 3: the panel stays

func hide_boss() -> void:                    # call when the SCHealthPhase is done
	if not sc_boss.visible:
		return
	_kill(_boss_tween)
	var t := _new_tween()
	t.tween_property(boss_panel, "modulate:a", 0.0, FADE_TIME)
	t.parallel().tween_property(boss_image, "modulate:a", 0.0, FADE_TIME)   # in case the intro was cut short
	t.tween_callback(sc_boss.hide)
	_boss_tween = t

# ---------- helpers ----------

func _new_tween() -> Tween:
	var t := create_tween()
	t.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return t

func _kill(t: Tween) -> void:
	if t and t.is_valid():
		t.kill()
