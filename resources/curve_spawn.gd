class_name CurveSpawn
extends SpawnPoint

const MAX_ENEMIES := 200                          # safety cap, so a tiny gap can't spawn thousands

@export var curve: Curve2D
@export var gap := 40.0                            # distance between enemies along the curve

func get_positions(_group: int, _offset: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	if curve == null or curve.point_count == 0:
		return out
	var length := curve.get_baked_length()
	if length <= 0.0:
		out.append(curve.get_point_position(0))   # a single-point curve still gives one enemy
		return out

	var step := maxf(gap, 0.01)
	var count := int(floor(length / step)) + 1    # a bigger gap fits fewer enemies
	if count > MAX_ENEMIES:
		push_warning("CurveSpawn: %d enemies capped to %d, raise the gap" % [count, MAX_ENEMIES])
		count = MAX_ENEMIES
	for i in count:
		out.append(curve.sample_baked(i * step))
	return out
