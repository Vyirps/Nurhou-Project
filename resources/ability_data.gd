class_name AbilityData
extends SkillData

@export var cooldowns: Array[float] = [10.0]   # cooldowns[0] = level 1

func get_cooldown(level: int) -> float:
	if cooldowns.is_empty():
		return 0.0
	return cooldowns[clampi(level, 1, cooldowns.size()) - 1]

func get_change_text(level: int) -> String:
	var text := super(level)
	var to := get_cooldown(level + 1)
	var line := ""
	if level <= 0:
		line = "Cooldown: %ss" % SkillAttribute.fmt(to)
	elif not is_equal_approx(get_cooldown(level), to):
		line = "Cooldown: %ss -> %ss" % [SkillAttribute.fmt(get_cooldown(level)), SkillAttribute.fmt(to)]
	if line != "":
		text = line if text.is_empty() else text + "\n" + line
	return text
