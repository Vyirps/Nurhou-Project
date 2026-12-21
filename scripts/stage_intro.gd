class_name StageIntro
extends Control

const FADE_TIME := 1.0
const HOLD_TIME := 3.0

@onready var stage_label: Label = $StageLabel
@onready var stage_desc: Label = $StageDesc

var _tween: Tween

func _ready() -> void:
	_set_alpha(0.0)
	hide()

func show_intro(stage_number: int, desc: String, is_final := false) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()

	stage_label.text = "Final Stage" if is_final else "Stage %d" % stage_number
	stage_desc.text = desc
	_set_alpha(0.0)
	show()

	_tween = create_tween()
	_tween.tween_property(stage_label, "modulate:a", 1.0, FADE_TIME)              # fade in
	_tween.parallel().tween_property(stage_desc, "modulate:a", 1.0, FADE_TIME)
	_tween.tween_interval(HOLD_TIME)                                              # hold
	_tween.tween_property(stage_label, "modulate:a", 0.0, FADE_TIME)              # fade out
	_tween.parallel().tween_property(stage_desc, "modulate:a", 0.0, FADE_TIME)
	_tween.tween_callback(hide)

func _set_alpha(a: float) -> void:
	stage_label.modulate.a = a
	stage_desc.modulate.a = a
