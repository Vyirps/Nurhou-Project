extends Control

@export var start_delay := 0.5
@export var fade_duration := 0.5
@export var target_rotation_degrees := 25.0
@export var rotation_duration := 0.2

func _ready() -> void:
	modulate.a = 0.0
	rotation_degrees = 0.0

	var tween := create_tween()

	tween.tween_interval(start_delay)

	tween.tween_property(
		self,
		"modulate:a",
		1.0,
		fade_duration
	)
	
	tween.tween_interval(0.2)

	tween.tween_property(
		self,
		"rotation_degrees",
		target_rotation_degrees,
		rotation_duration
	)
