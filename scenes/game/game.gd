class_name Game
extends Node2D

@export var difficulty : Difficulty.Type
@export var selected_character : PlayerData
@export_file("*.tscn") var menu_scene_path: String = "res://scenes/menu.tscn"
@export_file("*.tscn") var ending_scene_path: String = "res://scenes/game/ending.tscn"

var _leaving := false

@onready var bullet_factory: BulletFactory2D = $SubViewportContainer/SubViewport/Playfield/BulletFactory2D
@onready var stage_controller : StageController = $SubViewportContainer/SubViewport/Playfield/StageController
@onready var shoot_sfx: AudioStreamPlayer = $SubViewportContainer/SubViewport/Playfield/ShootFX
@onready var death_effects : DeathEffects = $SubViewportContainer/SubViewport/Playfield/DeathEffects
@onready var explosion_circles : ExplosionCircles = $SubViewportContainer/SubViewport/Playfield/ExplosionCircles
		
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("player_shoot"):
		GLOBALS.IS_TRYING_TO_SHOOT = true

	if event.is_action_released("player_shoot"):
		GLOBALS.IS_TRYING_TO_SHOOT = false

func _ready() -> void:
	GLOBALS.BULLET_FACTORY = bullet_factory
	GLOBALS.DEATH_EFFECTS = death_effects
	GLOBALS.EXPLOSION_CIRCLES = explosion_circles
	PointDrops.set_homing(null)         # the autoload outlives the game: don't carry "player at the top" over from the last run
	GLOBALS.BULLET_FACTORY.volley_spawned.connect(_on_volley_spawned)
	stage_controller.difficulty = difficulty
	stage_controller.selected_character = selected_character
	stage_controller.start()

func _on_volley_spawned(volley: BulletVolley2D, spawner: Node) -> void:
	if spawner == null:
		return
	if spawner.is_in_group(&"player_gun"):
		shoot_sfx.play()

## Ends the run and goes back to the main menu. Used by the pause menu and score screen.
func quit_to_menu() -> void:
	if _leaving:
		return
	_leaving = true
	_swap_to_menu.call_deferred()       # not mid-input: swap once this frame's input is done

func _swap_to_menu() -> void:
	var menu := (load(menu_scene_path) as PackedScene).instantiate()

	Score.reset()                       # the score lives in a static, so it would carry over otherwise
	GLOBALS.IS_TRYING_TO_SHOOT = false
	GLOBALS.FROZEN = false
	AudioManager.stop_music(0.3)        # stage / game over music shouldn't play over the menu

	var tree := get_tree()
	get_parent().remove_child(self)     # pause menu / death screen _exit_tree release their pauses now
	tree.root.add_child(menu)
	tree.current_scene = menu
	queue_free()

## Ends a cleared run and shows the ending. `results` is what SaveManager.submit_score returned
## (the score is already saved), so the ending's score screen can show it without saving again.
func go_to_ending(results: Dictionary) -> void:
	if _leaving:
		return
	_leaving = true
	_swap_to_ending.call_deferred(results)

func _swap_to_ending(results: Dictionary) -> void:
	var ending := (load(ending_scene_path) as PackedScene).instantiate() as Ending
	ending.results = results
	ending.difficulty = difficulty
	ending.selected_character = selected_character
	ending.game_scene_path = scene_file_path
	ending.menu_scene_path = menu_scene_path

	Score.reset()                       # already saved in results; a new run starts from 0
	GLOBALS.IS_TRYING_TO_SHOOT = false
	GLOBALS.FROZEN = false

	var tree := get_tree()
	get_parent().remove_child(self)     # pause menu / death screen _exit_tree release their pauses now
	tree.root.add_child(ending)
	tree.current_scene = ending
	queue_free()

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
