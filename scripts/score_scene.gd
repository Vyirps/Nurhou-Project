class_name ScoreScene
extends MarginContainer

const SELECTED := Color("f87c7c")
const UNSELECTED := Color("e8e8e87f")
const SCORE_DIGITS := 9
const HEADER_COUNT := 4            # RANK / SCORE / DATE / STAGE stay; everything after them is rebuilt

const ROW_FONT := preload("res://assets/general/touhou.ttf")
const ROW_COLOR := Color("ff403c")
const ROW_SHADOW := Color("0e020076")
const ROW_SHADOW_OUTLINE := 10
const ROW_FONT_SIZE := 18

@onready var title_label: Label = $VBoxContainer/GameOverLabel
@onready var difficulty_label: Label = $VBoxContainer/DifficultyLabel
@onready var score_value: RichTextLabel = $VBoxContainer/ScoreSection/ScoreValue
@onready var leaderboard_label: Label = $VBoxContainer/VBoxContainer/LeaderboardLabel
@onready var leaderboard_grid: GridContainer = $VBoxContainer/VBoxContainer/GridContainer
@onready var play_again_label: Label = $VBoxContainer/GridContainer/PlayAgainLabel
@onready var main_menu_label: Label = $VBoxContainer/GridContainer/MainMenuLabel

var _labels: Array[Label] = []
var _index := 0
var _restarting := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # still navigable if the game is paused behind it
	_labels = [play_again_label, main_menu_label]
	_select(0)

# Saves the run through SaveManager and fills the screen with the result.
# e.g. show_results(controller.selected_character.player_name, controller.difficulty,
#                   Score.instance.total, controller.get_stage_number(), controller.is_cleared())
func show_results(player_name: String, difficulty: Difficulty.Type, score: int, stage: int, cleared := false) -> void:
	show_saved_results(SaveManager.submit_score(player_name, difficulty, score, stage, cleared))

# Fills the screen from a SaveManager.submit_score result without saving again (the ending uses this).
# A non-empty `title` replaces the "Game Over!" heading.
func show_saved_results(data: Dictionary, title := "") -> void:
	if title != "":
		title_label.text = title
	var difficulty_name := _difficulty_name(data["difficulty"])

	difficulty_label.text = difficulty_name
	score_value.text = "%s [font_size=20]%s[/font_size]" % [
		_format_score(data["score"]),
		_ordinal(data["rank"]) if data["saved"] else "n/a",
	]
	leaderboard_label.text = "%s LEADERBOARD (%s):" % [str(data["player_name"]).to_upper(), difficulty_name]
	_populate_leaderboard(data["leaderboard"])
	_select(0)

# ---------- Leaderboard ----------

func _populate_leaderboard(entries: Array) -> void:
	# drop the editor preview row (and any previous fill), keep the headers
	while leaderboard_grid.get_child_count() > HEADER_COUNT:
		var child := leaderboard_grid.get_child(leaderboard_grid.get_child_count() - 1)
		leaderboard_grid.remove_child(child)
		child.queue_free()

	for i in SaveManager.MAX_ENTRIES:
		if i < entries.size():
			var e: Dictionary = entries[i]
			_add_cell(_ordinal(i + 1))
			_add_cell(_format_score(int(e.get("score", 0))))
			_add_cell(str(e.get("date", "")))
			_add_cell("CLEARED" if e.get("cleared", false) else "STAGE %d" % int(e.get("stage", 0)))
		else:
			for _n in 4:
				_add_cell("N/A")

func _add_cell(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_color_override(&"font_color", ROW_COLOR)
	label.add_theme_color_override(&"font_shadow_color", ROW_SHADOW)
	label.add_theme_constant_override(&"shadow_outline_size", ROW_SHADOW_OUTLINE)
	label.add_theme_font_override(&"font", ROW_FONT)
	label.add_theme_font_size_override(&"font_size", ROW_FONT_SIZE)
	leaderboard_grid.add_child(label)

# ---------- Formatting ----------

func _format_score(n: int) -> String:
	return "%0*d" % [SCORE_DIGITS, n]

func _difficulty_name(type: Difficulty.Type) -> String:
	return Difficulty.Type.keys()[type].capitalize()

func _ordinal(n: int) -> String:
	var suffix := "th"
	if n % 100 < 11 or n % 100 > 13:
		match n % 10:
			1: suffix = "st"
			2: suffix = "nd"
			3: suffix = "rd"
	return "%d%s" % [n, suffix]

# ---------- Menu ----------

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return

	if event.is_action_pressed(&"menu_nav_left"):
		get_viewport().set_input_as_handled()
		if not _restarting:
			_select(_index - 1)
			AudioManager.play_menu_nav()
	elif event.is_action_pressed(&"menu_nav_right"):
		get_viewport().set_input_as_handled()
		if not _restarting:
			_select(_index + 1)
			AudioManager.play_menu_nav()
	elif event.is_action_pressed(&"menu_select"):
		get_viewport().set_input_as_handled()
		if not _restarting:
			AudioManager.play_menu_ok()
		_activate()

func _select(i: int) -> void:
	_index = posmod(i, _labels.size())
	for n in _labels.size():
		_labels[n].add_theme_color_override(&"font_color", SELECTED if n == _index else UNSELECTED)

func _activate() -> void:
	match _index:
		0: _play_again()
		1: _main_menu()

# ---------- Play Again ----------

# Swaps the running Game for a fresh copy of the same scene, keeping the difficulty and character.
func _play_again() -> void:
	if _restarting:
		return
	var ending := _find_ending()
	if ending != null:
		_restarting = true
		ending.play_again()
		return
	var game := _find_game()
	if game == null:
		push_warning("ScoreScene: no Game node above the score screen, can't restart")
		return
	_restarting = true
	_restart.call_deferred(game)        # not mid-input: swap the scene once this frame's input is done

func _restart(game: Game) -> void:
	var packed: PackedScene = load(game.scene_file_path)
	var new_game := packed.instantiate() as Game
	new_game.difficulty = game.difficulty
	new_game.selected_character = game.selected_character

	Score.reset()                       # the score lives in a static, so it would carry over otherwise
	GLOBALS.IS_TRYING_TO_SHOOT = false
	GLOBALS.FROZEN = false

	var tree := get_tree()
	var parent := game.get_parent()
	var was_current := tree.current_scene == game
	parent.remove_child(game)           # its _exit_tree runs now, so the death screen's pause is released
	game.queue_free()
	parent.add_child(new_game)
	if was_current:
		tree.current_scene = new_game

func _main_menu() -> void:
	if _restarting:
		return
	var ending := _find_ending()
	if ending != null:
		_restarting = true
		ending.quit_to_menu()
		return
	var game := _find_game()
	if game == null:
		push_warning("ScoreScene: no Game node above the score screen, can't go to the menu")
		return
	_restarting = true
	game.quit_to_menu()

func _find_game() -> Game:
	var node := get_parent()
	while node != null and not node is Game:
		node = node.get_parent()
	return node as Game

func _find_ending() -> Ending:
	var node := get_parent()
	while node != null and not node is Ending:
		node = node.get_parent()
	return node as Ending
