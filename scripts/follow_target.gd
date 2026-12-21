class_name FollowTarget
extends MoveTarget

## Chases the player for travel_time seconds, moving straight toward the
## player's current position each frame at up to `speed` pixels per second.

## How fast the enemy moves toward the player, in pixels per second.
@export var speed := 150.0
## Node group the target is looked up in.
@export var target_group: StringName = &"player"

func get_point(context: Node) -> Vector2:
	var target := _find_target(context)
	if target:
		return target.global_position
	return (context as Node2D).global_position if context is Node2D else Vector2.ZERO

func append_move(tween: Tween, enemy: Node2D) -> void:
	# Per-call state, since this resource can be shared by many enemies.
	var state := {"last": 0.0}
	tween.tween_callback(func() -> void: state.last = 0.0)
	tween.tween_method(func(t: float) -> void:
		var dt: float = t - state.last
		state.last = t
		if dt <= 0.0 or not is_instance_valid(enemy):
			return
		var target := _find_target(enemy)
		if target == null:
			return
		enemy.global_position = enemy.global_position.move_toward(target.global_position, speed * dt),
		0.0, travel_time, travel_time).set_trans(Tween.TRANS_LINEAR)

func _find_target(context: Node) -> Node2D:
	if context == null or not context.is_inside_tree():
		return null
	return context.get_tree().get_first_node_in_group(target_group) as Node2D
