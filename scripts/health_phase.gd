class_name HealthPhase
extends Node

@export_range(0.0, 10000000.0) var health := 1000.0
@export var movement: MoveTarget
@export var phase_spawners: Array[PhaseSpawner]
@export var time_limit : float = 30.0
@export var bgm : AudioStream

@onready var bullet_damage : BulletDamage = preload("res://resources/enemy_bullet_damage.tres")
@onready var graze_zone : GrazeZone2D = preload("res://resources/player_graze_zone.tres")

var _actor: Node2D
var _tween: Tween
var _active := false
var _signal_driven := false
var boss: Boss
var controller: StageController
var player: BasePlayer

func activate(actor: Node2D) -> void:
	_actor = actor
	boss = actor as Boss
	controller = boss.controller
	player = controller.player
	_active = true
	_signal_driven = movement is PathTarget
	if _signal_driven:
		movement.moving.connect(_on_moving)
		movement.point_reached.connect(_on_point_reached)
	for s in phase_spawners:
		Difficulty.scale_spawner(s.spawner)
		s.on_phase_activated()
		s.spawner.set_shooting_enabled(true)
		s.spawner.process_mode = Node.PROCESS_MODE_INHERIT
		s.spawner.add_to_group(&"enemy_spawner")
		s.spawner.set_graze_enabled(true)
		s.spawner.set_graze_zones([graze_zone])
		s.spawner.set_graze_node_group(&"player")
		if s.spawner is BulletSpawner2D:
			s.spawner.spawn_data.shared_bullets_custom_data = bullet_damage
			s.spawner.spawn_data.set_collision_mask_from_array([GLOBALS.PLAYER_LAYER])
		if s.spawner is LaserSpawner2D:
			s.spawner.laser_data.collision_mask  = GLOBALS.PLAYER_LAYER
			s.spawner.laser_fired.connect(_on_laser_fired)
	_run_cycle()
	
func _on_laser_fired(laser: LaserVolley2D, _shot_index: int) -> void:
	laser.set_custom_data(bullet_damage)
	
func deactivate() -> void:
	_active = false
	if _tween and _tween.is_valid():
		_tween.kill()
	if _signal_driven:
		if movement.moving.is_connected(_on_moving):
			movement.moving.disconnect(_on_moving)
		if movement.point_reached.is_connected(_on_point_reached):
			movement.point_reached.disconnect(_on_point_reached)
		_signal_driven = false
	for s in phase_spawners:
		s.spawner.set_shooting_enabled(false)
		s.spawner.process_mode = Node.PROCESS_MODE_DISABLED

func _run_cycle() -> void:
	if not _active:
		return
	if movement == null:
		staying_action()
		return

	var has_move := movement is PointTarget or movement is RectTarget or movement is PathTarget
	var loops := movement is RectTarget or movement is PathTarget

	_tween = create_tween()
	if not _signal_driven:
		_tween.tween_callback(moving_action)
	if has_move:
		movement.append_move(_tween, _actor)
	else:
		_tween.tween_interval(movement.travel_time)
	if not _signal_driven:
		_tween.tween_callback(staying_action)
	_tween.tween_interval(movement.delay_next)

	if loops:
		if movement.travel_time + movement.delay_next <= 0.0:
			push_warning("%s: looping movement with zero travel_time and delay_next, not looping" % name)
		else:
			_tween.finished.connect(_run_cycle)

func _on_moving(enemy: Node2D) -> void:
	if enemy == _actor:
		moving_action()

func _on_point_reached(enemy: Node2D, _index: int) -> void:
	if enemy == _actor:
		staying_action()

func moving_action() -> void:
	for s in phase_spawners:
		s.set_shooting(s.when_moving != PhaseSpawner.WhenMoving.FALSE)

func staying_action() -> void:
	for s in phase_spawners:
		s.set_shooting(s.when_moving != PhaseSpawner.WhenMoving.TRUE)
