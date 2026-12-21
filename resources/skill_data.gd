class_name SkillData
extends Resource

enum Role { ATTACK, DODGE, DEFENSE }

const ATTACK_COLOR := Color(224 / 255.0, 88 / 255.0, 88 / 255.0)
const DODGE_COLOR := Color(67 / 255.0, 176 / 255.0, 86 / 255.0)
const DEFENSE_COLOR := Color(86 / 255.0, 179 / 255.0, 211 / 255.0)

@export var display_name := ""
@export var role: Role = Role.ATTACK          # colors the skill's name in the side bar and skill selection
@export var icon: Texture2D
@export_multiline var description := ""   # what it does, in general
@export var max_level := 5
@export var attributes: Array[SkillAttribute] = []
@export var scene: PackedScene                 # root must use a Skill / AbilitySkill script; SkillManager.take() spawns it under the player

static func role_color(r: Role) -> Color:
	match r:
		Role.DODGE:
			return DODGE_COLOR
		Role.DEFENSE:
			return DEFENSE_COLOR
	return ATTACK_COLOR

func get_role_color() -> Color:
	return role_color(role)

func get_value(attr_id: StringName, level: int) -> float:
	for a in attributes:
		if a.id == attr_id:
			return a.value_at(level)
	return 0.0

# "Bullets: 0 -> 1" lines for going from `level` to `level + 1`
func get_change_text(level: int) -> String:
	var lines := PackedStringArray()
	for a in attributes:
		var from := a.value_at(level)
		var to := a.value_at(level + 1)
		if not is_equal_approx(from, to):
			lines.append("%s: %s -> %s" % [a.label, a.fmt(from) + a.suffix, a.fmt(to) + a.suffix])
	return "\n".join(lines)
