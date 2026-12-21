class_name Skill
extends Node2D

signal changed

var data: SkillData
var player: BasePlayer
var level := 1

# Time effects (e.g. Gabriel's time acceleration) set this: every attribute whose suffix is
# "s" (seconds), and every ability cooldown, is divided by it. 1 = normal.
static var seconds_divisor := 1.0

func learn(p_data: SkillData, p_player: BasePlayer) -> void:
	data = p_data
	player = p_player
	_on_learned()
	changed.emit()

func level_up() -> void:
	if is_maxed():
		return
	level += 1
	_on_level_changed()
	changed.emit()

func remove() -> void:
	_on_removed()
	queue_free()

func is_maxed() -> bool:
	return level >= data.max_level

func get_value(attr_id: StringName) -> float:
	var v := data.get_value(attr_id, level)
	if not is_equal_approx(seconds_divisor, 1.0):
		for a in data.attributes:
			if a.id == attr_id and a.suffix.strip_edges() == "s":
				v /= maxf(seconds_divisor, 0.001)
				break
	return v

# Override these in each skill
func _on_learned() -> void: pass
func _on_level_changed() -> void: pass
func _on_removed() -> void: pass
