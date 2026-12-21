extends Button
class_name MenuButtonBase

@export var hover_offset := Vector2(-8, -5)
@export var hover_duration := 0.15

var original_position: Vector2
var tween: Tween
var is_selected := false

func _ready() -> void:
	original_position = position
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(_on_focus_exited)
	pressed.connect(execute_action)

func execute_action() -> void:
	pass

func _on_mouse_entered() -> void:
	animate_position(original_position + hover_offset)

func _on_mouse_exited() -> void:
	if not is_selected:
		animate_position(original_position)

func _on_focus_entered() -> void:
	is_selected = true
	animate_position(original_position + hover_offset)

func _on_focus_exited() -> void:
	is_selected = false
	animate_position(original_position)

func animate_position(target: Vector2) -> void:
	if tween and tween.is_running():
		tween.kill()

	tween = create_tween()
	tween.tween_property(
		self,
		"position",
		target,
		hover_duration
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
