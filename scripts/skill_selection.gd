class_name SkillSelection
extends Control

signal finished

const REASON := &"skill_selection"
const POWERUP_SFX := preload("res://assets/sfx/powerup.wav")

const ABILITY_COLOR := Color("10b961")
const PASSIVE_COLOR := Color("52b8df")
const EQUIP_COLOR := Color("4aad63")
const UPGRADE_COLOR := Color("42a9af")
const STAT_COLOR := "#29f897"
const REROLLS_LEFT_COLOR := Color8(79, 151, 82)
const REROLLS_EMPTY_COLOR := Color8(199, 78, 78)

const SELECTED_ALPHA := 1.0
const UNSELECTED_ALPHA := 0.5
const SELECTED_SCALE := Vector2(1.0, 1.0)
const UNSELECTED_SCALE := Vector2(0.8, 0.8)
const TWEEN_TIME := 0.15
const INPUT_DELAY := 0.4     # Z/X are ignored this long after opening, so a mashed key doesn't pick or reroll by accident

@onready var skills_grid: GridContainer = $VBoxContainer/Skills
@onready var cards: Array[Control] = [$VBoxContainer/Skills/Skill1, $VBoxContainer/Skills/Skill2]
@onready var reroll_label: RichTextLabel = $VBoxContainer/RerollValue

var _manager: SkillManager
var _choices: Array[SkillData] = []
var _index := 0
var _input_ready_at := 0
var _target_scale := {}      # card -> Vector2
var _tweens := {}            # card -> Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # works while the rest of the game is paused
	hide()
	# Containers reset their children's scale whenever they re-sort, so put it back afterwards
	skills_grid.sort_children.connect(_reapply_scale)

func _exit_tree() -> void:
	PauseManager.release(REASON)                # never leave the game stuck paused

# Offers up to two skills from the SkillManager's pool and waits until one is taken.
# Returns straight away when there's nothing to offer. Use with: await skill_selection.choose(manager)
func choose(manager: SkillManager) -> void:
	var choices := manager.get_choices(manager.skill_pool, cards.size())
	if choices.is_empty():
		return

	_manager = manager
	_choices = choices
	for i in cards.size():
		cards[i].visible = i < _choices.size()
		if cards[i].visible:
			_fill(cards[i], _choices[i])

	show()
	PauseManager.request(REASON)
	_input_ready_at = Time.get_ticks_msec() + int(INPUT_DELAY * 1000.0)
	_update_rerolls()
	_select(0, true)
	await finished

# ---------- Card contents ----------

func _fill(card: Control, data: SkillData) -> void:
	var box := card.get_node("Panel2/MarginContainer/VBoxContainer")
	var is_ability := data is AbilityData
	var owned := _manager.find(data) != null
	var level := _manager.level_of(data)

	var type_label: Label = box.get_node("SkillType")
	type_label.text = "ABILITY" if is_ability else "PASSIVE"
	type_label.add_theme_color_override(&"font_color", ABILITY_COLOR if is_ability else PASSIVE_COLOR)

	# both cards share one StyleBoxTexture in the scene, so each card gets its own copy
	var icon: Panel = box.get_node("PanelContainer/SkillIcon")
	var style := icon.get_theme_stylebox(&"panel").duplicate() as StyleBoxTexture
	if style == null:
		style = StyleBoxTexture.new()
	style.texture = data.icon
	icon.add_theme_stylebox_override(&"panel", style)

	var name_label: Label = box.get_node("HBoxContainer/SkillName")
	name_label.text = data.display_name
	name_label.add_theme_color_override(&"font_color", data.get_role_color())
	(box.get_node("HBoxContainer/SkillLevel") as Label).text = "LVL: %d" % (level + 1)
	(box.get_node("SkillDesc") as Label).text = data.description
	_fill_stats(box.get_node("HBoxContainer2"), data, level)

	var action: Label = box.get_node("Control/Panel/SkillAction")
	action.text = "UPGRADE" if owned else "EQUIP"
	action.add_theme_color_override(&"font_color", UPGRADE_COLOR if owned else EQUIP_COLOR)

# One StatsValue + StatsAttribute row per attribute. StatsValue/StatsAttribute in the scene are the
# first row and the template for the rest. A new skill lists every attribute; an upgrade lists only
# the ones that change.
func _fill_stats(grid: GridContainer, data: SkillData, level: int) -> void:
	var rows: Array = []      # [value_text, label]
	for a in data.attributes:
		var from := a.value_at(level)
		var to := a.value_at(level + 1)
		if level == 0 or not is_equal_approx(from, to):
			rows.append([_stat_text(from, to, a.suffix), a.label])
	if data is AbilityData and level > 0:
		var ability := data as AbilityData
		var cd_from := ability.get_cooldown(level)
		var cd_to := ability.get_cooldown(level + 1)
		if not is_equal_approx(cd_from, cd_to):
			rows.append([_stat_text(cd_from, cd_to, "s"), "cooldown"])

	var value_tpl: RichTextLabel = grid.get_node("StatsValue")
	var attr_tpl: Label = grid.get_node("StatsAttribute")
	for child in grid.get_children():
		if child != value_tpl and child != attr_tpl:
			grid.remove_child(child)
			child.queue_free()

	value_tpl.visible = not rows.is_empty()
	attr_tpl.visible = not rows.is_empty()
	for i in rows.size():
		var value := value_tpl if i == 0 else value_tpl.duplicate() as RichTextLabel
		var attr := attr_tpl if i == 0 else attr_tpl.duplicate() as Label
		if i > 0:
			grid.add_child(value)
			grid.add_child(attr)
		value.text = rows[i][0]
		attr.text = rows[i][1]

func _stat_text(from: float, to: float, suffix: String) -> String:
	return "+[color=%s]%s[/color] -> [color=%s]%s[/color]" % [
		STAT_COLOR, _fmt(from) + suffix, STAT_COLOR, _fmt(to) + suffix]

func _fmt(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else "%.2f" % v

# ---------- Selecting ----------

func _input(event: InputEvent) -> void:
	if not visible:
		return

	if event.is_action_pressed(&"menu_nav_left"):
		get_viewport().set_input_as_handled()
		if _choices.size() > 1:
			_select(_index - 1)
			AudioManager.play_menu_nav()
	elif event.is_action_pressed(&"menu_nav_right"):
		get_viewport().set_input_as_handled()
		if _choices.size() > 1:
			_select(_index + 1)
			AudioManager.play_menu_nav()
	elif event.is_action_pressed(&"menu_select"):
		get_viewport().set_input_as_handled()
		if Time.get_ticks_msec() >= _input_ready_at:
			AudioManager.play_menu_ok()
			_confirm()
	elif event.is_action_pressed(&"menu_back"):
		get_viewport().set_input_as_handled()
		if Time.get_ticks_msec() >= _input_ready_at and _reroll():
			AudioManager.play_menu_cancel()

# ---------- Rerolling ----------

# Swaps the offers for new ones and uses up a reroll. Does nothing (and keeps the reroll) when
# none are left or every skill that could be offered is already on screen. Returns true when it rerolled.
func _reroll() -> bool:
	if _manager.rerolls <= 0:
		return false
	var choices := _manager.get_choices(_manager.skill_pool, cards.size(), _choices)
	if choices.all(func(d): return _choices.has(d)):
		return false

	_manager.rerolls -= 1
	_choices = choices
	for i in cards.size():
		cards[i].visible = i < _choices.size()
		if cards[i].visible:
			_fill(cards[i], _choices[i])
			cards[i].modulate.a = 0.0               # fade the new cards in
	_update_rerolls()
	_select(_index)
	return true

func _update_rerolls() -> void:
	if reroll_label == null:
		return
	var left := _manager.rerolls
	var color := REROLLS_LEFT_COLOR if left > 0 else REROLLS_EMPTY_COLOR
	reroll_label.bbcode_enabled = true
	reroll_label.text = "Rerolls Left: [color=#%s]%d[/color]" % [color.to_html(false), left]

func _select(i: int, instant := false) -> void:
	_index = posmod(i, _choices.size())
	for n in _choices.size():
		var card := cards[n]
		var selected := n == _index
		var alpha := SELECTED_ALPHA if selected else UNSELECTED_ALPHA
		var target := SELECTED_SCALE if selected else UNSELECTED_SCALE
		_target_scale[card] = target
		card.pivot_offset = card.size / 2.0         # shrink toward the middle

		var old: Tween = _tweens.get(card)
		if old and old.is_valid():
			old.kill()
		if instant:
			card.modulate.a = alpha
			card.scale = target
			continue
		var t := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_property(card, "modulate:a", alpha, TWEEN_TIME)
		t.tween_property(card, "scale", target, TWEEN_TIME)
		_tweens[card] = t

func _reapply_scale() -> void:
	for card in _target_scale:
		var t: Tween = _tweens.get(card)
		card.pivot_offset = card.size / 2.0
		if not (t and t.is_running()):
			card.scale = _target_scale[card]

func _confirm() -> void:
	var data := _choices[_index]
	hide()
	PauseManager.release(REASON)
	GLOBALS.IS_TRYING_TO_SHOOT = Input.is_action_pressed(&"player_shoot")   # its release may have been missed while paused
	_manager.take(data)
	AudioManager.play_sfx(POWERUP_SFX)
	finished.emit()
