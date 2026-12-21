extends Control

@export var transition_duration := 1.0
@export var title_exit_offset := Vector2(-400, 0)
@export var buttons_enter_offset := Vector2(600, 0)
@export var options_transition_duration := 0.6
@export var menu_bgm: AudioStream               ## plays when the menu opens (crossfades from whatever was playing)

@onready var options: Control = $Options
@onready var options_grid: GridContainer = $Options/GridContainer

@onready var game_title: Control = $GameTitle
@onready var menu_buttons: Control = $MenuButtons
@onready var color_rect: ColorRect = $GrayScreen

@onready var buttons: Array[MenuButtonBase] = [
	$MenuButtons/StartGameButton,
	$MenuButtons/OptionsButton,
	$MenuButtons/QuitButton
]

var transitioning := false
var input_enabled := false
var menu_opened := false
var selected_index := 0

var options_open := false
var options_menu: OptionsMenu
var _title_home: Vector2
var _buttons_home: Vector2

func _ready() -> void:
	if menu_bgm:
		AudioManager.play_music(menu_bgm)
	color_rect.modulate.a = 0.0
	options_menu = OptionsMenu.new(options_grid)
	options_menu.back_requested.connect(close_options)
	options.visible = false
	options.position.x = -_screen_width()
	await get_tree().create_timer(1.0).timeout
	input_enabled = true

func _process(_delta: float) -> void:
	if not input_enabled or transitioning:
		return

	if options_open:
		_process_options_input()
		return

	if Input.is_action_just_pressed("menu_select"):

		if not menu_opened:
			AudioManager.play_menu_ok()
			transition_to_menu()
			return

		buttons[selected_index].execute_action()
		return

	if menu_opened and Input.is_action_just_pressed("menu_nav_up"):
		selected_index = (selected_index - 1 + buttons.size()) % buttons.size()
		update_selection()
		AudioManager.play_menu_nav()

	elif menu_opened and Input.is_action_just_pressed("menu_nav_down"):
		selected_index = (selected_index + 1) % buttons.size()
		update_selection()
		AudioManager.play_menu_nav()

func transition_to_menu() -> void:
	transitioning = true
	color_rect.visible = true

	var tween := create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN_OUT)
	
	tween.tween_property(color_rect, "modulate:a", 1.0, 1.5)

	tween.tween_property(
		game_title,
		"position",
		game_title.position + title_exit_offset,
		transition_duration
	)

	tween.tween_property(
		menu_buttons,
		"position",
		menu_buttons.position - buttons_enter_offset,
		transition_duration
	)

	await tween.finished

	menu_opened = true
	selected_index = 0
	update_selection()
	transitioning = false

func update_selection() -> void:
	buttons[selected_index].grab_focus()

# ---------- Options ----------

func _process_options_input() -> void:
	if Input.is_action_just_pressed("menu_select"):
		if options_menu.select():
			AudioManager.play_menu_ok()
	elif Input.is_action_just_pressed("menu_back"):
		AudioManager.play_menu_cancel()
		close_options()
	elif Input.is_action_just_pressed("menu_nav_up"):
		options_menu.move_tab(-1)
		AudioManager.play_menu_nav()
	elif Input.is_action_just_pressed("menu_nav_down"):
		options_menu.move_tab(1)
		AudioManager.play_menu_nav()
	elif Input.is_action_just_pressed("menu_nav_left"):
		if options_menu.change_value(-1):
			AudioManager.play_menu_nav()
	elif Input.is_action_just_pressed("menu_nav_right"):
		if options_menu.change_value(1):
			AudioManager.play_menu_nav()

# GameTitle slides out left, MenuButtons slides out right, Options slides in from the left.
func open_options() -> void:
	if transitioning or options_open:
		return
	AudioManager.play_menu_ok()
	transitioning = true
	_title_home = game_title.position
	_buttons_home = menu_buttons.position
	get_viewport().gui_release_focus()       # keep ui_* focus navigation off the hidden buttons

	options_menu.reset_selection()
	options.position.x = -_screen_width()
	options.visible = true

	var width := _screen_width()
	var tween := _options_tween()
	tween.tween_property(game_title, "position:x", _title_home.x - width, options_transition_duration)
	tween.tween_property(menu_buttons, "position:x", _buttons_home.x + width, options_transition_duration)
	tween.tween_property(options, "position:x", 0.0, options_transition_duration)
	await tween.finished

	options_open = true
	transitioning = false

# The same transition in reverse.
func close_options() -> void:
	if transitioning or not options_open:
		return
	transitioning = true
	options_open = false

	var tween := _options_tween()
	tween.tween_property(game_title, "position:x", _title_home.x, options_transition_duration)
	tween.tween_property(menu_buttons, "position:x", _buttons_home.x, options_transition_duration)
	tween.tween_property(options, "position:x", -_screen_width(), options_transition_duration)
	await tween.finished

	options.visible = false
	update_selection()                        # focus back on the Options button
	transitioning = false

func _options_tween() -> Tween:
	var tween := create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN_OUT)
	return tween

func _screen_width() -> float:
	return get_viewport_rect().size.x
