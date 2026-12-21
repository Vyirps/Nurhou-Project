class_name Score
extends RefCounted

enum Source {
	POWER_DROP, POINT_DROP, SPELL_BONUS, SPELL_EXTRA,
	DAMAGE, GRAZE, BULLET_CLEAR, STAGE_CLEAR,
}

signal changed(total: int, delta: int, source: Source)

static var instance := Score.new()

var total := 0
var difficulty_multiplier := 1.0

static func add(amount: int, source: Source) -> void:
	instance._add(amount, source)

static func reset() -> void:
	instance.total = 0
	instance.changed.emit(0, 0, Source.STAGE_CLEAR)   # lets the HUD refresh

func _add(amount: int, source: Source) -> void:
	if amount == 0:
		return
	total += amount
	changed.emit(total, amount, source)
