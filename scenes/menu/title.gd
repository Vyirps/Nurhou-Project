extends Label

@export var start_offset := Vector2(-250, -1050)
@export var animation_duration := 1.0
@export var start_delay := 0.2

func _ready() -> void:
	var target_position := position
	position = target_position + start_offset

	var tween := create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)

	tween.tween_interval(start_delay)

	tween.tween_property(
		self,
		"position",
		target_position,
		animation_duration
	)
