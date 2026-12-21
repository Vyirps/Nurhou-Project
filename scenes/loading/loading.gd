extends Control

@export var next_scene: PackedScene
@export var show_white_screen := true

func _ready() -> void:
	await get_tree().create_timer(3.0).timeout

	var scene := next_scene.instantiate()
	var white_screen := scene.get_node("WhiteScreen")

	white_screen.show_white_screen = show_white_screen

	get_tree().root.add_child(scene)
	get_tree().current_scene.queue_free()
	get_tree().current_scene = scene
