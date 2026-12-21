class_name MoveTarget
extends Resource

@export var delay_next : float = 1.0
@export var travel_time :float = 1.0

func get_point(_context: Node) -> Vector2:
	return Vector2.ZERO

func append_move(tween: Tween, enemy: Node2D) -> void:
	tween.tween_property(enemy, "global_position", get_point(enemy), travel_time)
