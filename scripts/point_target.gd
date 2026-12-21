class_name PointTarget
extends MoveTarget

@export var point := Vector2.ZERO

func get_point(_context: Node) -> Vector2:
	return point
