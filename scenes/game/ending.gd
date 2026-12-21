class_name Ending
extends Control

## One ending for now, whichever PlayerData was picked.
## Flow: the image fades in, then each line of `lines` fades in; menu_select fades it out and shows
## the next one. After the last line the image and text fade out and the score screen fades in.

@export var ending_image: Texture2D           ## leave empty to keep the texture set on EndingImage
@export var lines: Array[String] = [
	"The haze is gone.",
]
@export var ending_bgm: AudioStream           ## leave empty to fade out the stage music instead
@export var score_title := "All Clear!"       ## replaces "Game Over!" on the score screen

@export_group("Timing")
@export var image_fade_time := 2.0
@export var line_fade_time := 0.6
@export var score_fade_time := 0.8
@export_group("")

# set by Game.go_to_ending() before this is added to the tree
var results: Dictionary = {}
var difficulty: Difficulty.Type
var selected_character: PlayerData
var game_scene_path := "res://scenes/game/game.tscn"
var menu_scene_path := "res://scenes/menu.tscn"

@onready var content: Control = $VBoxContainer
@onready var image: TextureRect = $VBoxContainer/EndingImage
@onready var dialogue: Label = $VBoxContainer/Dialogue
@onready var score_backdrop: Control = $ScoreBackdrop
@onready var score_scene: ScoreScene = $ScoreBackdrop/ScoreScene

var _line := -1
var _busy := true          # true while something is fading; menu_select is ignored then
var _done := false         # true once the score screen is up (it handles its own input)
var _leaving := false
var _tween: Tween

func _ready() -> void:
	if ending_image:
		image.texture = ending_image
	image.modulate.a = 0.0
	dialogue.modulate.a = 0.0
	dialogue.text = ""
	score_backdrop.hide()
	score_backdrop.modulate.a = 0.0

	if ending_bgm:
		AudioManager.play_music(ending_bgm)
	else:
		AudioManager.stop_music(1.0)

	_tween = create_tween()
	_tween.tween_property(image, "modulate:a", 1.0, image_fade_time)
	_tween.tween_callback(_show_line.bind(0))

func _input(event: InputEvent) -> void:
	if _done or not event.is_action_pressed(&"menu_select"):
		return
	get_viewport().set_input_as_handled()
	if _busy:
		return
	_next()

func _next() -> void:
	_busy = true
	_tween = create_tween()
	_tween.tween_property(dialogue, "modulate:a", 0.0, line_fade_time)
	if _line + 1 < lines.size():
		_tween.tween_callback(_show_line.bind(_line + 1))
	else:
		_tween.tween_property(content, "modulate:a", 0.0, line_fade_time)
		_tween.tween_callback(_show_score)

func _show_line(i: int) -> void:
	if i >= lines.size():                 # no lines at all: straight to the score screen
		_show_score()
		return
	_line = i
	dialogue.text = lines[i]
	_busy = true
	_tween = create_tween()
	_tween.tween_property(dialogue, "modulate:a", 1.0, line_fade_time)
	_tween.tween_callback(func() -> void: _busy = false)

func _show_score() -> void:
	_done = true
	if not results.is_empty():
		score_scene.show_saved_results(results, score_title)
	score_backdrop.show()
	_tween = create_tween()
	_tween.tween_property(score_backdrop, "modulate:a", 1.0, score_fade_time)

# ---------- called by the ScoreScene ----------

func play_again() -> void:
	if _leaving:
		return
	_leaving = true
	_swap_to.call_deferred(game_scene_path, true)

func quit_to_menu() -> void:
	if _leaving:
		return
	_leaving = true
	AudioManager.stop_music(0.3)
	_swap_to.call_deferred(menu_scene_path, false)

func _swap_to(path: String, is_game: bool) -> void:
	var next := (load(path) as PackedScene).instantiate()
	if is_game:
		var game := next as Game
		game.difficulty = difficulty
		game.selected_character = selected_character

	Score.reset()
	GLOBALS.IS_TRYING_TO_SHOOT = false
	GLOBALS.FROZEN = false

	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(next)
	tree.current_scene = next
	queue_free()
