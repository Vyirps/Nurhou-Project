class_name BossBonus
extends Control

@export var display_time := 3.0

@onready var bonus_value: Label = $MarginContainer/HBoxContainer/BonusValue
@onready var sc_box: VBoxContainer = $VBoxContainer
@onready var sc_bonus_value: Label = $VBoxContainer/SCBonusValue

var _tween: Tween

func _ready() -> void:
	hide()

func show_bonuses(sc: SCHealthPhase, sc_bonus: bool) -> void:
	bonus_value.text = str(sc.spell_card_bonus)        # always shown
	sc_box.visible = sc_bonus                          # only when the bonus was earned
	if sc_bonus:
		sc_bonus_value.text = str(sc.spell_card_extra_bonus)

	if _tween and _tween.is_valid():
		_tween.kill()
	modulate.a = 1.0
	show()
	_tween = create_tween()
	_tween.tween_interval(display_time)
	_tween.tween_property(self, "modulate:a", 0.0, 3.0)
	_tween.tween_callback(hide)
