extends MenuButtonBase

@onready var color_rect: ColorRect = $"../../BlackScreen"
@export var next_scene: PackedScene

var is_transitioning := false

func _ready() -> void:
	super._ready()
	color_rect.modulate.a = 0.0

func execute_action() -> void:
	if is_transitioning:
		return

	is_transitioning = true
	AudioManager.play_menu_ok()
	color_rect.visible = true

	var tween := create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN_OUT)

	tween.tween_property(color_rect, "modulate:a", 1.0, 1.0)
	await tween.finished

	var scene := next_scene.instantiate()

	get_tree().root.add_child(scene)
	get_tree().current_scene.queue_free()
	get_tree().current_scene = scene
