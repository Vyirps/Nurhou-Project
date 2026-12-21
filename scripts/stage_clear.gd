class_name StageClear
extends Control

signal finished

const HIDDEN_POS := Vector2(0, 896)
const SHOWN_POS := Vector2(0, 0)
const SLIDE_TIME := 1.0
const HOLD_TIME := 3.0

# placeholders: set these to your real point values per unit
@export var stage_mpr := 1000
@export var power_mpr := 100
@export var graze_mpr := 10

# right-click each node and tick "Access as Unique Name"
@onready var bg: Control = %StageClearBG
@onready var details: Control = %StageDetails
@onready var stage_mpr_label: Label = %StageMPR
@onready var stage_product: Label = %StageProduct
@onready var power_mpr_label: Label = %PowerMPR
@onready var power_product: Label = %PowerProduct
@onready var graze_mpr_label: Label = %GrazeMPR
@onready var graze_product: Label = %GrazeProduct
@onready var rank_label: Label = %RankLabel
@onready var rank_mpr_label: Label = %RankMPR
@onready var total_value: Label = %TotalValue

var _tween: Tween
var _pending_total := 0

func _ready() -> void:
	details.hide()
	hide()

func show_results(stage_number: int, player: BasePlayer,
		difficulty: Difficulty.Type, rank_mpr: float) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()

	# 1. fill in the details
	var stage_total := stage_number * stage_mpr
	var power_total := player.power * power_mpr
	var graze_total := player.graze * graze_mpr
	_pending_total = roundi((stage_total + power_total + graze_total) * rank_mpr)

	stage_mpr_label.text = str(stage_mpr)
	stage_product.text = str(stage_total)
	power_mpr_label.text = str(power_mpr)
	power_product.text = str(power_total)
	graze_mpr_label.text = str(graze_mpr)
	graze_product.text = str(graze_total)

	rank_label.text = "%s Rank" % Difficulty.Type.keys()[difficulty].capitalize()
	rank_mpr_label.text = "%.1f" % rank_mpr
	total_value.text = str(_pending_total)

	details.show()
	bg.position = HIDDEN_POS
	bg.modulate.a = 0.0
	show()

	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# 2. the background fades in and slides up
	_tween.tween_property(bg, "position", SHOWN_POS, SLIDE_TIME)
	_tween.parallel().tween_property(bg, "modulate:a", 1.0, SLIDE_TIME)
	# 3. hold, then hide the details and add the points
	_tween.tween_interval(HOLD_TIME)
	_tween.tween_callback(_commit)
	# reverse the background animation
	_tween.tween_property(bg, "position", HIDDEN_POS, SLIDE_TIME)
	_tween.parallel().tween_property(bg, "modulate:a", 0.0, SLIDE_TIME)
	_tween.tween_callback(_finish)

func _commit() -> void:
	details.hide()
	Score.add(_pending_total, Score.Source.STAGE_CLEAR)
	finished.emit()

func _finish() -> void:
	hide()
