class_name SkillAttribute
extends Resource

@export var id: StringName               # what effect code reads, e.g. &"bullets"
@export var label := ""                  # what the player sees, e.g. "Bullets"
@export var suffix := ""                 # "s", "%", ...
@export var base_value := 0.0            # value at level 0 (not owned yet)
@export var values: Array[float] = []    # values[0] = level 1, values[1] = level 2, ...

func value_at(level: int) -> float:
	if level <= 0 or values.is_empty():
		return base_value
	return values[mini(level, values.size()) - 1]

static func fmt(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else str(snappedf(v, 0.01))
