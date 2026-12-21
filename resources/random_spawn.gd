class_name RandomSpawn
extends SpawnPoint

@export var min_x := 0.0
@export var max_x := 512.0
@export var min_y := -60.0
@export var max_y := -60.0

func get_positions(group: int, offset: Vector2) -> PackedVector2Array:
	var base := Vector2(randf_range(min_x, max_x), randf_range(min_y, max_y))   # one pick per burst
	var out := PackedVector2Array()
	for i in maxi(group, 1):
		out.append(base + offset * i)             # the group keeps its formation
	return out
