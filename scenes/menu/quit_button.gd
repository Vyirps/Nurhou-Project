extends MenuButtonBase

var _quitting := false

func execute_action() -> void:
	if _quitting:
		return
	_quitting = true
	AudioManager.play_menu_ok()
	await get_tree().create_timer(0.25).timeout   # let the sound play before the window closes
	get_tree().quit()
