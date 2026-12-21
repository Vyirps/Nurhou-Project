class_name AbilitySkill
extends Skill

var cooldown_left := 0.0

func _ready() -> void:
	set_process(false)

func cooldown_total() -> float:
	return (data as AbilityData).get_cooldown(level) / maxf(Skill.seconds_divisor, 0.001)

func is_ready() -> bool:
	return cooldown_left <= 0.0

func try_activate() -> bool:
	if not is_ready():
		return false
	cooldown_left = cooldown_total()
	set_process(true)
	activate()
	return true

func activate() -> void:     # override this
	pass

func _process(delta: float) -> void:
	cooldown_left = minf(maxf(cooldown_left - delta, 0.0), cooldown_total())   # a cooldown already running shrinks too
	if cooldown_left <= 0.0:
		set_process(false)
