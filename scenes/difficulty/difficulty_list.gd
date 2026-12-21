
extends Control

enum MenuState {
	INACTIVE,
	DIFFICULTY,
	CHARACTER_SELECT
}

@export_group("Difficulty Panels")
@export var difficulty_panels: Array[Control] = []
@export var hover_offset: Vector2 = Vector2(-8, -5)
@export var hover_duration: float = 0.15
@export var unselected_opacity: float = 0.5

@export_group("State 1")
@export var state1_header: Control
@export var difficulty_margin: Control
@export var state1_header_target: Vector2 = Vector2(0, 100)
@export var state1_margin_target: Vector2 = Vector2(200, 150)
@export var state1_duration: float = 0.5

@export_group("State 2")
@export var state2_header: Control
@export var state2_header_target: Vector2 = Vector2(0, 100)
@export var state2_selected_panel_target: Vector2 = Vector2(50, 500)
@export var state2_second_header: Control
@export var state2_second_header_target: Vector2 = Vector2(0, 200)
@export var character_selector: Control
@export var character_selector_target: Vector2 = Vector2(800, 250)
@export var state2_duration: float = 0.5
@export var characters: Array[CharacterOption] = []
@export var switch_duration: float = 0.3

@onready var image_surface: TextureRect = $CharacterSelect/ImageSurface

@export_group("Animation")
@export var offscreen_padding: float = 40.0
@export var transition_type: Tween.TransitionType = Tween.TRANS_QUAD
@export var transition_ease: Tween.EaseType = Tween.EASE_OUT

@export_group("Scene")
@export_file("*.tscn") var previous_scene_path: String = "res://scenes/menu.tscn"
@export_file("*.tscn") var game_scene_path: String = "res://scenes/game/game.tscn"
@export var start_fade_duration: float = 0.5

@onready var texture_rect: TextureRect = $Background

var current_state: MenuState = MenuState.INACTIVE
var selected_index: int = 0

## Held once the player confirms a difficulty (panels are ordered like Difficulty.Type).
var selected_difficulty: Difficulty.Type = Difficulty.Type.NORMAL

var current_index: int = 0
var is_transitioning: bool = false
var cube_material: ShaderMaterial
var transition_direction: float = 1.0


var panel_positions: Array[Vector2] = []
var panel_opacities: Array[float] = []
var state2_saved_positions: Array[Vector2] = []
var state2_saved_opacities: Array[float] = []

var state1_header_start: Vector2
var state1_margin_start: Vector2
var state2_header_start: Vector2
var state2_second_header_start: Vector2
var character_selector_start: Vector2

var _tweens: Dictionary = {}


func _ready() -> void:
	if difficulty_panels.size() != 4:
		push_error("Assign exactly four difficulty panels in order: Easy, Normal, Hard, Lunatic.")
		return

	if state1_header == null or difficulty_margin == null:
		push_error("Assign State 1 Header and Difficulty Margin.")
		return

	if state2_header == null or state2_second_header == null or character_selector == null:
		push_error("Assign all State 2 controls.")
		return
		
	if characters.is_empty():
		push_error("Assign at least one CharacterOption in Characters.")
		return

	if image_surface.material == null:
		push_error("ImageSurface needs a ShaderMaterial.")
		return
		
	cube_material = image_surface.material.duplicate() as ShaderMaterial
	image_surface.material = cube_material
	image_surface.texture = characters[current_index].portrait
	cube_material.set_shader_parameter("progress", 0.0)
		
	texture_rect.modulate.a = 0.0

	var tween := create_tween()
	tween.tween_property(texture_rect, "modulate:a", 1.0, 1.0)
	
	for panel in difficulty_panels:
		panel_positions.append(panel.position)
		panel_opacities.append(panel.modulate.a)

	state1_header_start = Vector2(
		state1_header_target.x,
		-state1_header.size.y - offscreen_padding
	)

	state1_margin_start = Vector2(
		get_viewport_rect().size.x + offscreen_padding,
		state1_margin_target.y
	)

	state2_header_start = state1_header_start

	state2_second_header_start = Vector2(
		state2_second_header_target.x,
		-state2_second_header.size.y - offscreen_padding
	)

	character_selector_start = Vector2(
		get_viewport_rect().size.x + offscreen_padding,
		character_selector_target.y
	)

	state1_header.position = state1_header_start
	difficulty_margin.position = state1_margin_start

	state2_second_header.position = state2_second_header_start
	character_selector.position = character_selector_start

	state2_header.modulate.a = 1.0
	state2_second_header.modulate.a = 1.0
	character_selector.modulate.a = 1.0

	apply_difficulty_selection(false)
	animate_stage1_header(true)
	animate_stage1_margin(true)
	
	await wait_for_transition(state1_duration)
	current_state = MenuState.DIFFICULTY


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return

	match current_state:
		MenuState.DIFFICULTY:
			if event.is_action("menu_nav_up"):
				change_difficulty(-1)
				get_viewport().set_input_as_handled()
			elif event.is_action("menu_nav_down"):
				change_difficulty(1)
				get_viewport().set_input_as_handled()
			elif event.is_action("menu_select"):
				enter_state2()
				get_viewport().set_input_as_handled()
			elif event.is_action("menu_back"):
				exit_state1()
				get_viewport().set_input_as_handled()

		MenuState.CHARACTER_SELECT:
			if event.is_action("menu_back"):
				exit_state2()
				get_viewport().set_input_as_handled()
			elif event.is_action("menu_select"):
				start_game()
				get_viewport().set_input_as_handled()
			elif event.is_action("menu_nav_right"):
				show_next()
			elif event.is_action("menu_nav_left"):
				show_previous()


func change_difficulty(direction: int) -> void:
	if current_state != MenuState.DIFFICULTY:
		return

	selected_index = wrapi(
		selected_index + direction,
		0,
		difficulty_panels.size()
	)

	apply_difficulty_selection(true)
	AudioManager.play_menu_nav()


func apply_difficulty_selection(animated: bool = true) -> void:
	for i in range(difficulty_panels.size()):
		var panel := difficulty_panels[i]
		var target_position := panel_positions[i]
		var target_opacity := unselected_opacity

		if i == selected_index:
			target_position += hover_offset
			target_opacity = 1.0

		var duration := hover_duration if animated else 0.0

		move_control(panel, target_position, duration)
		animate_property(
			panel,
			"modulate:a",
			target_opacity,
			duration
		)


func animate_stage1_header(forward: bool) -> void:
	var target := state1_header_target if forward else state1_header_start
	move_control(state1_header, target, state1_duration)


func animate_stage1_margin(forward: bool) -> void:
	var target := state1_margin_target if forward else state1_margin_start
	move_control(difficulty_margin, target, state1_duration)

func exit_state1() -> void:
	if current_state != MenuState.DIFFICULTY:
		return

	AudioManager.play_menu_cancel()
	current_state = MenuState.INACTIVE

	animate_stage1_header(false)
	animate_stage1_margin(false)

	for i in range(difficulty_panels.size()):
		move_control(difficulty_panels[i], panel_positions[i], state1_duration)
		animate_property(
			difficulty_panels[i],
			"modulate:a",
			panel_opacities[i],
			state1_duration
		)

	await wait_for_transition(state1_duration)

	var packed: PackedScene = load(previous_scene_path)
	var scene := packed.instantiate()

	var old_scene := get_tree().current_scene
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	old_scene.queue_free()

func enter_state2() -> void:
	if current_state != MenuState.DIFFICULTY:
		return

	AudioManager.play_menu_ok()
	current_state = MenuState.INACTIVE
	selected_difficulty = selected_index as Difficulty.Type

	state2_saved_positions.clear()
	state2_saved_opacities.clear()

	for i in range(difficulty_panels.size()):
		state2_saved_positions.append(difficulty_panels[i].global_position)
		state2_saved_opacities.append(difficulty_panels[i].modulate.a)

	animate_state2_header(true)
	animate_state2_panels(true)
	animate_state2_second_header(true)
	animate_character_selector(true)
	
	await wait_for_transition(state2_duration)
	current_state = MenuState.CHARACTER_SELECT


func exit_state2() -> void:
	if current_state != MenuState.CHARACTER_SELECT:
		return

	AudioManager.play_menu_cancel()
	current_state = MenuState.INACTIVE

	animate_state2_header(false)
	animate_state2_panels(false)
	animate_state2_second_header(false)
	animate_character_selector(false)
	
	await wait_for_transition(state2_duration)
	current_state = MenuState.DIFFICULTY

## The character currently shown on the player selection.
func get_selected_character() -> PlayerData:
	if characters.is_empty():
		return null
	return characters[current_index].player_data


func start_game() -> void:
	if current_state != MenuState.CHARACTER_SELECT or is_transitioning:
		return

	var character := get_selected_character()
	if character == null:
		push_error("Character %d has no PlayerData assigned." % current_index)
		return

	AudioManager.play_menu_ok()
	current_state = MenuState.INACTIVE

	var fade := create_tween()
	fade.tween_property(self, "modulate", Color.BLACK, start_fade_duration)
	await fade.finished

	var packed: PackedScene = load(game_scene_path)
	var game := packed.instantiate() as Game
	# Set before add_child so Game._ready() passes them to the StageController.
	game.difficulty = selected_difficulty
	game.selected_character = character

	var old_scene := get_tree().current_scene
	get_tree().root.add_child(game)
	get_tree().current_scene = game
	old_scene.queue_free()

func animate_state2_header(forward: bool) -> void:
	var target: Vector2

	if forward:
		target = Vector2(
			-state2_header.size.x - offscreen_padding,
			state2_header_target.y
		)
	else:
		target = state2_header_target

	move_control(state2_header, target, state2_duration)


func animate_state2_panels(forward: bool) -> void:
	for i in range(difficulty_panels.size()):
		var panel := difficulty_panels[i]

		if forward:
			if i == selected_index:
				animate_property(panel, "global_position", state2_selected_panel_target, state2_duration)
				animate_property(panel, "modulate:a", unselected_opacity, state2_duration)
			else:
				var offscreen_position := Vector2(-panel.size.x - offscreen_padding, panel.global_position.y)
				animate_property(panel, "global_position", offscreen_position, state2_duration)
		else:
			animate_property(panel, "global_position", state2_saved_positions[i], state2_duration)
			animate_property(panel, "modulate:a", state2_saved_opacities[i], state2_duration)
			
func animate_state2_second_header(forward: bool) -> void:
	var target := state2_second_header_target if forward else state2_second_header_start
	move_control(state2_second_header, target, state2_duration)


func animate_character_selector(forward: bool) -> void:
	var target := character_selector_target if forward else character_selector_start
	move_control(character_selector, target, state2_duration)


func move_control(control: Control, target_position: Vector2, duration: float) -> void:
	var key := "%s:position" % control.get_instance_id()

	if _tweens.has(key):
		var previous: Tween = _tweens[key]
		if previous.is_running():
			previous.kill()

	_tweens.erase(key)

	if duration <= 0.0:
		control.position = target_position
		return

	var tween := create_tween()
	_tweens[key] = tween
	tween.set_trans(transition_type)
	tween.set_ease(transition_ease)
	tween.tween_property(control, "position", target_position, duration)

	tween.finished.connect(func() -> void:
		if _tweens.get(key) == tween:
			_tweens.erase(key)
	)
	
func wait_for_transition(duration: float) -> void:
	await get_tree().create_timer(duration).timeout
	
func animate_property(
	node: Control,
	property: String,
	target_value: Variant,
	duration: float
) -> void:
	var key := "%s:%s" % [node.get_instance_id(), property]

	if _tweens.has(key):
		var previous: Tween = _tweens[key]

		if previous.is_running():
			previous.kill()

	_tweens.erase(key)

	if duration <= 0.0:
		node.set_indexed(NodePath(property), target_value)
		return

	var tween := create_tween()
	_tweens[key] = tween

	tween.set_trans(transition_type)
	tween.set_ease(transition_ease)
	tween.tween_property(node, property, target_value, duration)

	tween.finished.connect(func() -> void:
		if _tweens.get(key) == tween:
			_tweens.erase(key)
	)
	
func show_next() -> void:
	if is_transitioning or characters.size() < 2 or cube_material == null:
		return

	transition_direction = 1.0
	var next_index := (current_index + 1) % characters.size()
	await transition_to(next_index)

func show_previous() -> void:
	if is_transitioning or characters.size() < 2 or cube_material == null:
		return

	transition_direction = -1.0
	var previous_index := wrapi(current_index - 1, 0, characters.size())
	await transition_to(previous_index)

func transition_to(target_index: int) -> void:
	is_transitioning = true
	AudioManager.play_menu_nav()

	cube_material.set_shader_parameter("direction", transition_direction)
	cube_material.set_shader_parameter("next_texture", characters[target_index].portrait)
	cube_material.set_shader_parameter("progress", 0.0)

	var tween := create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(
		cube_material,
		"shader_parameter/progress",
		1.0,
		switch_duration
	)

	await tween.finished

	current_index = target_index
	image_surface.texture = characters[current_index].portrait
	cube_material.set_shader_parameter("progress", 0.0)

	is_transitioning = false
