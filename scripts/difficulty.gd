class_name Difficulty

enum Type {
	EASY,
	NORMAL,
	HARD,
	LUNATIC
}

const MULTIPLIER := {
	Type.EASY: 0.75,
	Type.NORMAL: 1.0,
	Type.HARD: 1.25,
	Type.LUNATIC: 1.5,
}

## Set by StageController.start() so enemies and bosses can read it.
static var current: Type = Type.NORMAL

static func multiplier() -> float:
	return MULTIPLIER.get(current, 1.0)

## Scales a spawner once: higher difficulty fires faster and spawns more bullets.
static func scale_spawner(spawner: Node) -> void:
	if spawner == null or spawner.has_meta(&"difficulty_scaled"):
		return
	spawner.set_meta(&"difficulty_scaled", true)   # never scale the same spawner twice
	var m := multiplier()
	if is_equal_approx(m, 1.0):
		return
	for prop in [&"shoot_interval_sec", &"shoot_interval_max_sec", &"shoot_initial_delay_sec"]:
		if prop in spawner:
			spawner.set(prop, spawner.get(prop) / m)
	for prop in [&"burst_count", &"helper_bullets_amount"]:
		if prop in spawner:
			spawner.set(prop, maxi(1, roundi(spawner.get(prop) * m)))
