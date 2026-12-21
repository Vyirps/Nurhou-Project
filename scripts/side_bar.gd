class_name SideBar
extends Control

@onready var difficulty_label: Label = %Difficulty
@onready var stage_label: Label = %Stage
@onready var hscore_value: Label = %HScoreValue
@onready var score_value: Label = %ScoreValue
@onready var player_fill: HBoxContainer = %PlayerFill
@onready var player_icon: TextureRect = %PlayerValue
@onready var bomb_fill: HBoxContainer = %BombFill
@onready var bomb_icon: TextureRect = %BombValue
@onready var power_bar: ProgressBar = %PowerBar
@onready var power_value: Label = %PowerValue
@onready var graze_value: Label = %GrazeValue

@export var ability_slots: Array[SkillSlot]
@export var passive_slots: Array[SkillSlot]

var _hscore := 0
var _skills: SkillManager
const SCORE_DIGITS := 9

func _ready() -> void:
	# the original icons only act as templates
	player_icon.hide()
	bomb_icon.hide()

	hscore_value.text = _format_score(_hscore)
	score_value.text = _format_score(0)

# called by StageController.start() (through the HUD) once the character and difficulty are known
func load_high_score(player_name: String, difficulty: Difficulty.Type) -> void:
	_hscore = SaveManager.get_high_score(player_name, difficulty)
	hscore_value.text = _format_score(_hscore)

# ---------- Difficulty & Stage ----------

func _format_score(n: int) -> String:
	return "%0*d" % [SCORE_DIGITS, n]
	
func set_difficulty(type: Difficulty.Type) -> void:
	difficulty_label.text = Difficulty.Type.keys()[type].capitalize()

func set_stage(number: int, is_final := false) -> void:
	stage_label.text = "Final Stage" if is_final else "Stage %d" % number

# ---------- Score ----------

func on_score_changed(total: int, _delta: int, _source: Score.Source) -> void:
	score_value.text = _format_score(total)
	if total > _hscore:
		_hscore = total
		hscore_value.text = _format_score(total)

# ---------- Player & Bomb ----------

func set_lives(n: int) -> void:
	_set_icons(player_fill, player_icon, n)

func set_bombs(n: int) -> void:
	_set_icons(bomb_fill, bomb_icon, n)

func _set_icons(fill: HBoxContainer, template: TextureRect, n: int) -> void:
	while fill.get_child_count() - 1 < n:
		var icon := template.duplicate() as TextureRect
		icon.show()
		fill.add_child(icon)
	while fill.get_child_count() - 1 > n:
		var last := fill.get_child(fill.get_child_count() - 1)
		fill.remove_child(last)
		last.queue_free()

# ---------- Power & Graze ----------

func set_power(value: int, max_value: int) -> void:
	power_bar.max_value = max_value
	power_bar.value = value
	power_value.text = str(value) if value < max_value else "MAX"

func set_graze(value: int) -> void:
	graze_value.text = str(value)

func bind_skills(manager: SkillManager) -> void:
	unbind_skills()
	_skills = manager
	manager.ability_added.connect(_on_ability_added)
	manager.passive_added.connect(_on_passive_added)

	# skills that were learned before the HUD bound
	for i in manager.abilities.size():
		ability_slots[i].bind(manager.abilities[i])
	for i in manager.passives.size():
		passive_slots[i].bind(manager.passives[i])

func unbind_skills() -> void:
	if _skills:
		if _skills.ability_added.is_connected(_on_ability_added):
			_skills.ability_added.disconnect(_on_ability_added)
		if _skills.passive_added.is_connected(_on_passive_added):
			_skills.passive_added.disconnect(_on_passive_added)
	_skills = null
	for s in ability_slots:
		s.clear()
	for s in passive_slots:
		s.clear()

func _on_ability_added(i: int, skill: AbilitySkill) -> void:
	ability_slots[i].bind(skill)

func _on_passive_added(i: int, skill: Skill) -> void:
	passive_slots[i].bind(skill)
