class_name EnemyWaves
extends Node

signal finished
signal enemy_spawned(enemy: Enemy)

@export var enemy_data_list: Array[EnemyData]
@export var loop: int = 1
@export var loop_interval: float = 1.0
@export var delay_next: float = 10.0

var enemy_parent: Node
var _tweens: Array[Tween] = []
var _pending := 0
var _run_id := 0

func start() -> void:
	stop()
	_run_loop(0)

func _run_loop(l: int) -> void:
	_tweens.clear()
	_pending = enemy_data_list.size()
	if _pending == 0:
		_finish_loop(l)
		return

	for data in enemy_data_list:
		var t := create_tween()
		t.tween_interval(data.spawn_delay)
		for n in data.spawn_amount:
			t.tween_callback(_spawn_group.bind(data))
			if n < data.spawn_amount - 1:
				t.tween_interval(data.spawn_interval)
		t.finished.connect(_on_item_done.bind(l), CONNECT_ONE_SHOT)
		_tweens.append(t)

func _on_item_done(l: int) -> void:
	_pending -= 1
	if _pending == 0:
		_finish_loop(l)

func _finish_loop(l: int) -> void:
	var current_run := _run_id

	if l < maxi(loop, 1) - 1:
		await get_tree().create_timer(loop_interval, false).timeout
		if current_run != _run_id:
			return
		_run_loop(l + 1)
	else:
		await get_tree().create_timer(delay_next, false).timeout
		if current_run != _run_id:
			return
		finished.emit()

func stop() -> void:
	_run_id += 1

	for t in _tweens:
		if t and t.is_valid():
			t.kill()

	_tweens.clear()
	_pending = 0

func _spawn_group(data: EnemyData) -> void:
	if data.enemy == null:
		return
	var parent: Node = enemy_parent if enemy_parent else get_parent()

	if data.spawn_point == null:                  # old behaviour: the enemy places itself
		for i in maxi(data.spawn_group, 1):
			var e := data.enemy.instantiate() as Enemy
			parent.add_child(e)
			e.position += data.spawn_offset * i
			enemy_spawned.emit(e)
		return

	for pos in data.spawn_point.get_positions(data.spawn_group, data.spawn_offset):
		var enemy := data.enemy.instantiate() as Enemy
		enemy.position = pos
		parent.add_child(enemy)
		enemy_spawned.emit(enemy)
