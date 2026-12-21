class_name Boss
extends Area2D

signal died
signal defeated
signal phase_started(phase: BossPhase)

const START_POSITION := Vector2(384, -70)
const CENTER_POSITION := Vector2(384, 200)
const MOVE_TIME := 1.5
const DEATH_BURST_INTERVAL := 0.2
const DEATH_BURST_TIME := 1.0
const AURA_FADE_TIME := 0.5

@export var boss_phases: Array[BossPhase]
@export var bgm: AudioStream
@export var retreat := false
@export var character: CharacterData
@export var dialogue_entries: Array[BossDialogueEntry]
@export var default_entry: BossDialogueEntry   # fallback if no entry matches the player's character
@export var phase_gap := 2.0  

@export_group("Aura")
@export var aura_texture: Texture2D                 # leave empty to use the built-in placeholder circle
@export var aura_size := 256.0                      # diameter in pixels
@export var aura_spin_speed := 45.0                 # degrees per second, negative spins the other way
@export_range(0.0, 1.0) var aura_alpha := 0.6

@onready var death_sfx : AudioStream = preload("res://assets/sfx/boss_death.wav")
@onready var damage_sfx : AudioStream = preload("res://assets/sfx/damage.wav")
@onready var dying_sfx : AudioStream = preload("res://assets/sfx/dying.wav")
@onready var bullet_damage : BulletDamage = preload("res://resources/enemy_bullet_damage.tres")

var stage: Stage
var controller: StageController
var dialogue_box : DialogueBox
var selected_character: CharacterData

var _phase_index := -1
var _entry: BossDialogueEntry
var _dying := false
var _between_phases := false
var _aura: AuraCircle
var _aura_tween: Tween

func _ready() -> void:
	_resolve_movement_paths(self)
	_disable_phase_spawners()
	_aura = AuraCircle.new()
	_aura.name = "Aura"
	_aura.show_behind_parent = true
	_aura.modulate.a = 0.0
	_aura.hide()
	add_child(_aura)
	move_child(_aura, 0)                        # first child, so it draws behind the boss sprite

# Turns off every gun in every boss phase > health phase > phase spawner, so they don't
# have to be unticked in the editor. HealthPhase.activate() turns its own ones back on.
func _disable_phase_spawners() -> void:
	for bp in boss_phases:
		if bp == null:
			continue
		for hp in bp.health_phases:
			if hp == null:
				continue
			for s in hp.phase_spawners:
				if s == null or s.spawner == null:
					continue
				s.spawner.set_shooting_enabled(false)
				s.spawner.process_mode = Node.PROCESS_MODE_DISABLED

# BlastBullets2D looks up spawn_data.shared_movement_pattern_path from the bullet volley, which lives
# under a BulletFactory2D, so a path like "../Path2D" set in the inspector is never found. This turns
# each relative path into an absolute one, read from the spawner, so it works the way it looks in the editor.
func _resolve_movement_paths(node: Node) -> void:
	for child in node.get_children():
		_resolve_movement_paths(child)
	if not node is BulletSpawner2D:
		return
	var data: BulletVolleyData2D = node.get("spawn_data")
	if data == null:
		return
	var path: NodePath = data.shared_movement_pattern_path
	if path.is_empty() or path.is_absolute():
		return
	var target := node.get_node_or_null(path)
	if target == null:
		push_warning("%s: movement pattern path %s not found from the spawner" % [node.name, path])
		return
	data = data.duplicate()                         # don't change the saved resource or other bosses using it
	data.shared_movement_pattern_path = target.get_path()
	node.set("spawn_data", data)

func start() -> void:
	collision_layer = 0
	collision_mask = 0
	dialogue_box = controller.hud.dialogue
	selected_character = controller.selected_character
	_entry = _get_entry()
	global_position = START_POSITION          # new
	show()
	await _move_to(CENTER_POSITION)           # new, before the dialogue
	if _entry and not _entry.starting_dialogue.is_empty():
		controller.player.enable_guns(false)
		dialogue_box.play(_entry, _entry.starting_dialogue, selected_character, character)
		await dialogue_box.finished
	controller.player.enable_guns(true)
	if bgm != null:
		AudioManager.play_music(bgm)
	collision_layer = GLOBALS.ENEMY_LAYER
	collision_mask = GLOBALS.ENEMY_LAYER
	_start_next_phase()
	add_to_group(&"enemy")

func _get_entry() -> BossDialogueEntry:
	for e in dialogue_entries:
		if e.character == selected_character:
			return e
	return default_entry

func _start_next_phase() -> void:
	var has_next := _phase_index + 1 < boss_phases.size()
	if _phase_index >= 0 and has_next and phase_gap > 0.0:
		_move_to(CENTER_POSITION)
		_between_phases = true
		var t := create_tween()
		t.tween_interval(phase_gap)
		t.tween_callback(_begin_phase)
	else:
		_begin_phase()

func _begin_phase() -> void:
	_between_phases = false
	_phase_index += 1
	if _phase_index >= boss_phases.size():
		on_death()
		return
	var p := boss_phases[_phase_index]
	phase_started.emit(p)                       # the boss bar shows here...
	_show_aura()
	p.finished.connect(_start_next_phase, CONNECT_ONE_SHOT)
	p.activate(self)

func phases_remaining() -> int:
	return boss_phases.size() - 1 - _phase_index
	
func take_damage(amount: int, _element: StringName = &"") -> void:
	if _phase_index >= 0 and _phase_index < boss_phases.size():
		boss_phases[_phase_index].take_damage(amount)
		AudioManager.play_damage(damage_sfx)

func on_death() -> void:
	if _dying:
		return
	_dying = true
	if not retreat: 
		await _death_sequence()
	else:
		GLOBALS.DEATH_EFFECTS.add_burst(global_position, Color.WHITE, 10.0)       
	_dying = false
	_hide_aura()
	defeated.emit()                             # ...and hides here
	set_deferred("monitorable", false)
	remove_from_group(&"enemy")
	for volley in GLOBALS.BULLET_FACTORY.get_active_volleys():
		if volley.shared_bullets_custom_data is BulletDamage:
			volley.homing_follow(BulletTargets2D.new())
	AudioManager.play_sfx(death_sfx)

	if _entry and not _entry.ending_dialogue.is_empty():
		if not retreat:
			hide()
		dialogue_box.play(_entry, _entry.ending_dialogue, selected_character, character)
		controller.player.enable_guns(false)
		await dialogue_box.finished
		controller.player.enable_guns(true)
	if retreat:
		await _move_to(START_POSITION)
	died.emit()
	queue_free()

func _death_sequence() -> void:
	GLOBALS.DEATH_EFFECTS.add_burst(global_position, Color.WHITE, 10.0)
	var t := create_tween()
	var elapsed := 0.0
	while elapsed < DEATH_BURST_TIME:                        # bursts at 0, 0.3, 0.6, 0.9 s
		t.tween_callback(_death_burst)
		var step := minf(DEATH_BURST_INTERVAL, DEATH_BURST_TIME - elapsed)
		t.tween_interval(step)
		elapsed += step
	await t.finished
	GLOBALS.DEATH_EFFECTS.add_burst(global_position, Color.WHITE, 10.0)
	controller.shake_screen(0.6, 30.0)        # then the shake

func _death_burst() -> void:
	if GLOBALS.EXPLOSION_CIRCLES:
			GLOBALS.EXPLOSION_CIRCLES.burst(global_position, 50, 1000.0, 32.0)
	AudioManager.play_spam(dying_sfx)
			
func _move_to(target: Vector2) -> void:
	var t := create_tween()
	t.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "global_position", target, MOVE_TIME)
	await t.finished

# ---------- aura ----------

func _show_aura() -> void:
	_aura.texture = aura_texture
	_aura.size = aura_size
	_aura.spin_speed = aura_spin_speed
	_aura.queue_redraw()
	_aura.show()
	_fade_aura(aura_alpha, false)

func _hide_aura() -> void:
	if _aura and _aura.visible:
		_fade_aura(0.0, true)

func _fade_aura(to: float, hide_after: bool) -> void:
	if _aura_tween and _aura_tween.is_valid():
		_aura_tween.kill()
	_aura_tween = create_tween()
	_aura_tween.tween_property(_aura, "modulate:a", to, AURA_FADE_TIME)
	if hide_after:
		_aura_tween.tween_callback(_aura.hide)

class AuraCircle extends Node2D:
	var texture: Texture2D
	var size := 256.0
	var spin_speed := 45.0

	func _process(delta: float) -> void:
		if visible:
			rotation += deg_to_rad(spin_speed) * delta

	func _draw() -> void:
		var r := size * 0.5
		if texture:
			draw_texture_rect(texture, Rect2(Vector2(-r, -r), Vector2(size, size)), false)
			return
		# placeholder: two rings, an eight-pointed star and small rings at its points
		var col := Color(0.6, 0.85, 1.0)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 96, col, 2.0, true)
		draw_arc(Vector2.ZERO, r * 0.88, 0.0, TAU, 96, col, 1.0, true)
		var pts: Array[Vector2] = []
		for i in 8:
			pts.append(Vector2.from_angle(TAU * i / 8.0) * r * 0.88)
		for i in 8:
			draw_line(pts[i], pts[(i + 3) % 8], col, 1.5, true)
		for pt in pts:
			draw_arc(pt, r * 0.07, 0.0, TAU, 24, col, 1.5, true)
		draw_arc(Vector2.ZERO, r * 0.3, 0.0, TAU, 64, col, 1.5, true)
