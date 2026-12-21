class_name RectTarget
extends MoveTarget

@export var min_x := 0.0
@export var max_x := 100.0
@export var min_y := 0.0
@export var max_y := 100.0

func get_point(_context: Node) -> Vector2:
	return Vector2(randf_range(min_x, max_x), randf_range(min_y, max_y))
