class_name Stage
extends Node2D

signal stage_cleared

@export var stage_desc: String 
@export var waves: Array[EnemyWaves]
@export var mini_boss_scene: PackedScene
@export var stage_boss_scene: PackedScene
@export var mini_boss_start: int = -1
@export var stage_bgm: AudioStream
@export var background_texture: Texture2D
@export var scroll_speed := 120.0
@export var boss_start_delay := 1.0           # seconds between picking a skill and the boss showing up

@export_group("Boss Drops")
@export var mini_boss_drops_bomb := false     # drop a bomb item where the mini boss is defeated
@export var mini_boss_drops_life := false     # drop an extra life item where the mini boss is defeated
@export var stage_boss_drops_bomb := false
@export var stage_boss_drops_life := false
@export_group("")

var active_enemies: Array[Enemy] = []

var mini_boss: Boss
var stage_boss: Boss

var _wave_index := 0
var _mini_boss_done := false
var controller : StageController
var player : Node

func activate() -> void:
	player = controller.player
	show()
	AudioManager.play_music(stage_bgm)
	process_mode = Node.PROCESS_MODE_INHERIT
	for w in waves:
		w.enemy_parent = controller.player.get_parent()
		if not w.enemy_spawned.is_connected(_on_enemy_spawned):
			w.enemy_spawned.connect(_on_enemy_spawned)
	controller.hud.stageintro.show_intro(controller._stage_index + 1, stage_desc, controller.is_final_stage())
	_start_next_wave()

func _spawn_boss(scene: PackedScene) -> Boss:
	var boss := scene.instantiate() as Boss
	boss.controller = controller
	boss.position = Boss.START_POSITION          # set before add_child, so there's no flash at the origin
	controller.player_parent.add_child(boss)
	boss.phase_started.connect(controller.hud.bind_boss)
	boss.phase_started.connect(controller.background.bind_boss)
	boss.died.connect(controller.hud.unbind_boss)
	boss.died.connect(controller.background.unbind_boss)
	boss.defeated.connect(controller.hud.unbind_boss)
	boss.defeated.connect(controller.background.unbind_boss)
	return boss
	
func _start_next_wave() -> void:
	if mini_boss_scene and not _mini_boss_done and _wave_index == mini_boss_start:
		_clear_enemies()
		await _offer_skills()                    # before the mini boss shows up
		_start_mini_boss()
		return

	if _wave_index >= waves.size():
		_clear_enemies()
		if stage_boss_scene:
			await _offer_skills()                # before the stage boss shows up
		_start_stage_boss()
		return

	var w := waves[_wave_index]
	_wave_index += 1
	w.finished.connect(_start_next_wave, CONNECT_ONE_SHOT)
	w.start()

func _clear_enemies() -> void:
	for enemy in active_enemies.duplicate():
		if is_instance_valid(enemy):
			enemy.queue_free()
	active_enemies.clear()

func _start_mini_boss() -> void:
	mini_boss = _spawn_boss(mini_boss_scene)
	mini_boss.died.connect(_on_mini_boss_defeated, CONNECT_ONE_SHOT)
	mini_boss.defeated.connect(_drop_extras.bind(mini_boss, mini_boss_drops_bomb, mini_boss_drops_life), CONNECT_ONE_SHOT)
	mini_boss.start()

func _on_mini_boss_defeated() -> void:
	_mini_boss_done = true
	_start_next_wave()

func _offer_skills() -> void:
	var has_choices := not controller.skills.get_choices(controller.skills.skill_pool).is_empty()
	await controller.hud.skillselection.choose(controller.skills)
	if has_choices and boss_start_delay > 0.0:    # only wait if the selection screen was actually shown
		await get_tree().create_timer(boss_start_delay, false).timeout

func _start_stage_boss() -> void:
	if stage_boss_scene == null:
		stage_cleared.emit()
		return
	stage_boss = _spawn_boss(stage_boss_scene)
	stage_boss.died.connect(stage_cleared.emit, CONNECT_ONE_SHOT)
	stage_boss.defeated.connect(_drop_extras.bind(stage_boss, stage_boss_drops_bomb, stage_boss_drops_life), CONNECT_ONE_SHOT)
	stage_boss.start()

# Called on Boss.defeated (the boss is still where it died). Only drops what this stage has ticked.
func _drop_extras(boss: Boss, bomb: bool, life: bool) -> void:
	if not (bomb or life) or not is_instance_valid(boss):
		return
	PointDrops.queue_extra_drop(boss.global_position, 1 if bomb else 0, 1 if life else 0)

func _on_enemy_spawned(enemy: Enemy) -> void:
	active_enemies.append(enemy)
	enemy.died.connect(_remove_enemy.bind(enemy), CONNECT_ONE_SHOT)
	enemy.tree_exited.connect(_remove_enemy.bind(enemy), CONNECT_ONE_SHOT)

func _remove_enemy(enemy: Enemy) -> void:
	active_enemies.erase(enemy)

func deactivate() -> void:
	for w in waves:
		w.stop()
	_clear_enemies()
	process_mode = Node.PROCESS_MODE_DISABLED
	hide()
