extends Label

@export var start_offset := Vector2(0, 2050)
@export var animation_duration := 1.0

func _ready() -> void:
	var target_position := position

	position = target_position + start_offset

	var tween := create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)

	tween.tween_property(
		self,
		"position",
		target_position,
		animation_duration
	)
