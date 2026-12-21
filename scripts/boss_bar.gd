class_name BossBar
extends Control

const FILL_TIME := 0.5
const EASE_TIME := 0.15

@onready var phase_value: Label = $MarginContainer/HBoxContainer/PhaseProgress/PhaseValue
@onready var phase_bar: ProgressBar = $MarginContainer/HBoxContainer/PhaseProgress/Control/PhaseBar
@onready var time_left: Label = $MarginContainer/HBoxContainer/TimeLeft

var _phase: BossPhase
var _tween: Tween
var _first := true

func _ready() -> void:
	hide()

func bind(phase: BossPhase) -> void:
	unbind()
	_phase = phase
	_first = true
	phase_bar.value = 0.0
	phase.health_changed.connect(_on_health_changed)
	phase.time_changed.connect(_on_time_changed)
	phase.health_phase_changed.connect(_on_health_phase_changed)
	show()

func unbind() -> void:
	if _phase and is_instance_valid(_phase):
		_phase.health_changed.disconnect(_on_health_changed)
		_phase.time_changed.disconnect(_on_time_changed)
		_phase.health_phase_changed.disconnect(_on_health_phase_changed)
	_phase = null
	if _tween and _tween.is_valid():
		_tween.kill()
	hide()

func _on_health_changed(value: int, max_value: int) -> void:
	phase_bar.max_value = max_value
	_animate_to(value, FILL_TIME if _first else EASE_TIME)
	_first = false

func _on_health_phase_changed(index: int) -> void:
	phase_value.text = str(_phase.boss.phases_remaining())      # was: health_phases.size() - 1 - index
	time_left.visible = _phase.health_phases[index].time_limit > 0.0

func _on_time_changed(t: float) -> void:
	time_left.text = "%d" % ceili(t)

func _animate_to(target: float, duration: float) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(phase_bar, "value", target, duration)
