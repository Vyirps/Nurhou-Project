extends ColorRect

var show_white_screen := false

func _ready() -> void:
	visible = show_white_screen
	modulate.a = 1.0

	if show_white_screen:
		var tween = create_tween()
		tween.tween_property(self, "modulate:a", 0.0, 4.0)
