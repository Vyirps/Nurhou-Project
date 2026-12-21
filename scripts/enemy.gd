class_name Enemy
extends Area2D

signal died

@onready var bullet_damage : BulletDamage = preload("res://resources/enemy_bullet_damage.tres")
@onready var death_sfx : AudioStream = preload("res://assets/sfx/enemy_death.wav")
@onready var graze_zone : GrazeZone2D = preload("res://resources/player_graze_zone.tres")

@export_group("Pathing")
@export var path_points : Array[MoveTarget]
@export var shoot_path : int = 0
## How many times the whole path_points sequence repeats after the first run.
## 0 = play once. -1 = repeat forever.
@export var loops : int = 0

@export_group("Shooting")
@export var spawners : Array[PatternSpawner2D]
@export var fade_in : bool = false
@export var fade_in_time := 0.5

@export_group("Attributes")
@export var health : int = 100
@export var lifetime : float = 30.0
@export var invulnerable : bool = false

@export_group("Sprite Spin")
## Keep rotating the sprite for as long as the enemy is alive.
@export var spin_sprite := false
## Degrees per second. Negative spins counter-clockwise.
@export var spin_speed := 180.0
## Sprite to rotate. Leave empty to use the child named "Sprite2D".
@export var spin_node: Node2D
@export var track_player := false

@export_group("Point Drops")
@export var power_drop_range := Vector2i(0, 1)  
@export var point_drop_range := Vector2i(0, 1)

@onready var notifier: VisibleOnScreenNotifier2D = $VisibleOnScreenNotifier2D
var death_color := Color(1.0, 0.55, 0.65)

var current_path := 0
var shooting := false
var _fading := false
var _loops_left := 0

var _was_seen := false
var spawn_offset := Vector2.ZERO

func _ready() -> void:
	add_to_group(&"enemy")
	collision_layer = GLOBALS.ENEMY_LAYER
	collision_mask = 0
	for spawner in spawners:
		Difficulty.scale_spawner(spawner)
		spawner.add_to_group(&"enemy_spawner")
		spawner.set_graze_enabled(true)
		spawner.set_graze_zones([graze_zone])
		spawner.set_graze_node_group(&"player")
		if spawner is BulletSpawner2D:
			spawner.graze_enabled = true
			var data := spawner.spawn_data.duplicate() as BulletVolleyData2D
			data.shared_bullets_custom_data = bullet_damage
			data.collision_layer = 0
			data.collision_mask = GLOBALS.PLAYER_LAYER
			spawner.spawn_data = data  
			data.max_life_time = 100.0
		if spawner is LaserSpawner2D:
			spawner.laser_data.collision_mask  = GLOBALS.PLAYER_LAYER
			spawner.laser_fired.connect(_on_laser_fired)
		
	if spin_node == null:
		spin_node = get_node_or_null(^"Sprite2D") as Node2D
	global_position += spawn_offset
	notifier.screen_entered.connect(_on_screen_entered)
	notifier.screen_exited.connect(_on_screen_exited)
	if fade_in:
		modulate.a = 0.01
	for gun in spawners:
		gun.set_shooting_enabled(false)
	_loops_left = loops
	_start_path()
	_set_active(false)
	
func _on_laser_fired(laser: LaserVolley2D, _shot_index: int) -> void:
	laser.set_custom_data(bullet_damage)
	
func _process(delta: float) -> void:
	if lifetime <= 0.0:
		queue_free()
		return
	
	lifetime -= delta
	if spin_sprite and spin_node:
		spin_node.rotation += deg_to_rad(spin_speed) * delta
	if track_player:
		var player := get_tree().get_first_node_in_group(&"player") as Node2D
		if player:
			look_at(player.global_position)
	
func _on_screen_entered() -> void:
	if fade_in and not _was_seen:
		_fading = true
		var tween := create_tween()
		tween.tween_property(self, "modulate:a", 1.0, fade_in_time)
		tween.tween_callback(_on_fade_finished)
	elif not _fading:
		_set_active(true)
	_was_seen = true
	_start_shooting()

func _on_fade_finished() -> void:
	_fading = false
	if notifier.is_on_screen():
		_set_active(true)

func _on_screen_exited() -> void:
	_set_active(false)
	if _was_seen:
		queue_free()

func _start_path() -> void:
	_run_step(0)
	
func _start_shooting() -> void:
	if shooting and _was_seen:
		for gun in spawners:
			gun.set_shooting_enabled(true)

func _run_step(i: int) -> void:
	if shoot_path == i and not shooting:
		shooting = true
		_start_shooting()

	if i >= path_points.size():
		# Sequence finished: go again if loops remain.
		if path_points.is_empty() or _loops_left == 0:
			return
		if _loops_left > 0:
			_loops_left -= 1
		_run_step(0)
		return

	var path := path_points[i]

	var _path_tween = create_tween()
	_path_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	path.append_move(_path_tween, self)
	_path_tween.tween_interval(path.delay_next)
	_path_tween.finished.connect(_run_step.bind(i + 1))

func _set_active(on: bool) -> void:
	set_deferred("monitorable", on and not invulnerable)

func take_damage(amount: int, _element: StringName = &"") -> void:
	health -= amount
	if health <= 0:
		_on_death()

func _on_death() -> void:
	PointDrops.queue_drop(global_position, power_drop_range, point_drop_range)
	GLOBALS.DEATH_EFFECTS.add_burst(global_position, death_color)
	AudioManager.play_spam(death_sfx, -6.0)
	died.emit()
	queue_free()
