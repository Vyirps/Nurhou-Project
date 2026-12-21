class_name DeathScreen
extends Panel

const REASON := &"death_screen"
const BLUR_SHADER := preload("res://scenes/game/death_screen_blur.gdshader")

@export_range(0.0, 5.0, 0.1) var blur_amount := 2.0   # 0 = no blur; the panel colour's alpha sets the tint

@onready var score_scene: ScoreScene = $ScoreScene
@onready var game_over_bgm: AudioStream = preload("res://assets/bgm/game_over.mp3")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # runs (with the ScoreScene inside it) while the tree is paused
	var blur := ShaderMaterial.new()
	blur.shader = BLUR_SHADER
	blur.set_shader_parameter(&"blur_amount", blur_amount)
	material = blur                             # only the panel background; ScoreScene keeps its own material
	hide()

func _exit_tree() -> void:
	PauseManager.release(REASON)                # never leave the game stuck paused

# Saves the run, fills the score screen, pauses everything else and plays the game over music.
func show_death(player_name: String, difficulty: Difficulty.Type, score: int, stage: int, cleared := false) -> void:
	if visible:
		return                                  # already showing, don't submit the score twice
	score_scene.show_results(player_name, difficulty, score, stage, cleared)
	show()
	PauseManager.request(REASON)
	AudioManager.play_music(game_over_bgm)
