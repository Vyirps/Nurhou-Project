class_name VectorSpawn
extends SpawnPoint

@export var position := Vector2.ZERO

func get_positions(group: int, offset: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in maxi(group, 1):
		out.append(position + offset * i)         # a line of enemies, as before
	return out
