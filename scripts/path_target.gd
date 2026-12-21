class_name PathTarget
extends MoveTarget

signal point_reached(enemy: Node2D, index: int)
signal moving(enemy: Node2D)

enum TimeMode { PER_SEGMENT, TOTAL }
enum LoopMode { OFF, PING_PONG, CONTINUOUS }

@export var curve: Curve2D
@export var time_mode := TimeMode.TOTAL
@export var loop_mode := LoopMode.OFF
@export var point_delay := 0.0
@export var reverse := false
## When true, the node first travels to the path's starting point (curve
## coordinates are treated as global positions), then follows the path.
## When false, the path is followed relative to where the node already is.
@export var in_path := false
## Seconds taken to reach the path's starting point when in_path is true.
@export var in_path_time := 1.0
## Mirror the path's shape left/right around its starting point.
@export var flip_h := false
## Mirror the path's shape up/down around its starting point.
@export var flip_v := false
## How many times the path repeats after the first play.
## 0 = no repeats with loop_mode OFF, and infinite with PING_PONG or CONTINUOUS.
@export var loop_count := 0

func append_move(tween: Tween, enemy: Node2D) -> void:
	var count := curve.point_count
	if count < 2:
		return
	var length := curve.get_baked_length()

	var offsets: Array[float] = []
	for i in count:
		var o: float
		if i == 0:
			o = 0.0
		elif i == count - 1:
			o = length
		else:
			o = maxf(curve.get_closest_offset(curve.get_point_position(i)), offsets[i - 1])
		offsets.append(o)

	var order: Array[int] = []
	for i in count:
		order.append(count - 1 - i if reverse else i)

	var shape_start := curve.sample_baked(offsets[order[0]])
	var flip := Vector2(-1.0 if flip_h else 1.0, -1.0 if flip_v else 1.0)
	var state := {"origin": Vector2.ZERO}
	var first := order[0]

	# in_path: the first trip goes to the starting point over in_path_time, without
	# moving_action. Every later loop goes from the end point back to the starting point
	# as a normal moving segment (moving_action), then waits delay_next at the starting
	# point before heading to the second point.
	if in_path:
		var done: Dictionary = enemy.get_meta(&"path_in_done", {})
		if not done.has(get_instance_id()):
			done[get_instance_id()] = true
			enemy.set_meta(&"path_in_done", done)
			tween.tween_property(enemy, "global_position", shape_start, in_path_time)
		else:
			var back_time := travel_time
			if time_mode == TimeMode.TOTAL:
				var end_pos := shape_start + (curve.sample_baked(offsets[order[count - 1]]) - shape_start) * flip
				back_time = travel_time * end_pos.distance_to(shape_start) / maxf(length, 0.001)
			tween.tween_callback(func() -> void: moving.emit(enemy))
			tween.tween_property(enemy, "global_position", shape_start, back_time).set_trans(Tween.TRANS_LINEAR)
			tween.tween_callback(func() -> void: point_reached.emit(enemy, first))
			tween.tween_interval(delay_next)
			tween.tween_callback(func() -> void: state.origin = shape_start)
			_append_body(tween, enemy, offsets, order, length, shape_start, flip, state)
			return

	tween.tween_callback(func() -> void:
		state.origin = shape_start if in_path else enemy.global_position
		point_reached.emit(enemy, first))
	if point_delay > 0.0:
		tween.tween_interval(point_delay)
	_append_body(tween, enemy, offsets, order, length, shape_start, flip, state)

func _append_segments(tween: Tween, enemy: Node2D, offsets: Array[float], order: Array[int], length: float, shape_start: Vector2, flip: Vector2, state: Dictionary) -> void:
	var count := order.size()
	for k in range(1, count):
		var from := offsets[order[k - 1]]
		var to := offsets[order[k]]
		var duration := travel_time
		if time_mode == TimeMode.TOTAL:
			duration = travel_time * absf(to - from) / maxf(length, 0.001)
		var idx := order[k]

		tween.tween_callback(func() -> void: moving.emit(enemy))
		tween.tween_method(func(d: float) -> void:
			enemy.global_position = state.origin + (curve.sample_baked(d) - shape_start) * flip,
			from, to, duration).set_trans(Tween.TRANS_LINEAR)
		tween.tween_callback(func() -> void: point_reached.emit(enemy, idx))

		if point_delay > 0.0 and k < count - 1:
			tween.tween_interval(point_delay)

func _append_body(tween: Tween, enemy: Node2D, offsets: Array[float], order: Array[int], length: float, shape_start: Vector2, flip: Vector2, state: Dictionary) -> void:
	# travel_time <= 0 would make an infinite loop with no duration, so don't loop.
	if travel_time <= 0.0 or (loop_mode == LoopMode.OFF and loop_count <= 0):
		_append_segments(tween, enemy, offsets, order, length, shape_start, flip, state)
		return

	# Finite: unroll the cycles straight into the tween, so it finishes
	# and Enemy moves on to the next path_points entry.
	if loop_count > 0:
		for c in loop_count + 1:
			if c > 0 and delay_next > 0.0:
				tween.tween_interval(delay_next)
			_append_cycle(tween, enemy, offsets, order, length, shape_start, flip, state, c > 0)
		return

	# Infinite (PING_PONG / CONTINUOUS with loop_count 0): never finishes.
	var body := enemy.create_tween()
	body.set_loops()
	_append_cycle(body, enemy, offsets, order, length, shape_start, flip, state, false)
	if delay_next > 0.0:
		body.tween_interval(delay_next)
	tween.tween_subtween(body)

func _append_cycle(tween: Tween, enemy: Node2D, offsets: Array[float], order: Array[int], length: float, shape_start: Vector2, flip: Vector2, state: Dictionary, restart_here: bool) -> void:
	# OFF mode: each repeat replays the path from wherever the enemy is now.
	if restart_here and loop_mode == LoopMode.OFF:
		tween.tween_callback(func() -> void: state.origin = enemy.global_position)

	_append_segments(tween, enemy, offsets, order, length, shape_start, flip, state)

	if loop_mode == LoopMode.PING_PONG:
		if point_delay > 0.0:
			tween.tween_interval(point_delay)
		var back_order: Array[int] = []
		for i in range(order.size() - 1, -1, -1):
			back_order.append(order[i])
		_append_segments(tween, enemy, offsets, back_order, length, shape_start, flip, state)
	elif loop_mode == LoopMode.CONTINUOUS:
		var end_offset := (curve.sample_baked(offsets[order[order.size() - 1]]) - shape_start) * flip
		if end_offset.length() > 0.5: # closed paths already end at the start
			var back_time := travel_time
			if time_mode == TimeMode.TOTAL:
				back_time = travel_time * end_offset.length() / maxf(length, 0.001)
			tween.tween_callback(func() -> void: moving.emit(enemy))
			tween.tween_property(enemy, "global_position", -end_offset, back_time).as_relative().set_trans(Tween.TRANS_LINEAR)
			tween.tween_callback(func() -> void: point_reached.emit(enemy, order[0]))
