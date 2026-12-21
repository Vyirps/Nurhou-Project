class_name PauseMenu
extends Control

const REASON := &"pause_menu"
const SELECTED := Color("f87c7c")
const UNSELECTED := Color("e8e8e87f")

@onready var resume_label: Label = $VBoxContainer/ResumeLabel
@onready var quit_label: Label = $VBoxContainer/QuitGameLabel

var can_pause := true            # set to false during moments that shouldn't be pausable
var _labels: Array[Label] = []
var _index := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # keeps running while the tree is paused
	_labels = [resume_label, quit_label]
	hide()

func _exit_tree() -> void:
	PauseManager.release(REASON)                # never leave the game stuck paused
	AudioManager.set_music_paused(false)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		if visible:
			_close()
		elif can_pause and not PauseManager.is_requested(DeathScreen.REASON) \
				and not PauseManager.is_requested(SkillSelection.REASON):   # no pausing over these screens
			_open()
		return

	if not visible:
		return

	if event.is_action_pressed(&"menu_nav_up"):
		get_viewport().set_input_as_handled()
		_select(_index - 1)
		AudioManager.play_menu_nav()
	elif event.is_action_pressed(&"menu_nav_down"):
		get_viewport().set_input_as_handled()
		_select(_index + 1)
		AudioManager.play_menu_nav()
	elif event.is_action_pressed(&"menu_select"):
		get_viewport().set_input_as_handled()
		AudioManager.play_menu_ok()
		_activate()

# Closes the menu if it's open and stops it from opening again (used once the run is cleared).
func lock() -> void:
	can_pause = false
	if visible:
		_close()

func _open() -> void:
	_select(0)
	show()
	PauseManager.request(REASON)
	AudioManager.set_music_paused(true)

func _close() -> void:
	hide()
	PauseManager.release(REASON)
	AudioManager.set_music_paused(false)

func _select(i: int) -> void:
	_index = posmod(i, _labels.size())
	for n in _labels.size():
		_labels[n].add_theme_color_override(&"font_color", SELECTED if n == _index else UNSELECTED)

func _activate() -> void:
	match _index:
		0: _close()                  # Resume
		1: _quit_to_menu()

func _quit_to_menu() -> void:
	var node := get_parent()
	while node != null and not node is Game:
		node = node.get_parent()
	if node == null:
		push_warning("PauseMenu: no Game node above the pause menu, can't go to the menu")
		return
	(node as Game).quit_to_menu()
