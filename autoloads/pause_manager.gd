extends Node

signal pause_changed(paused: bool)

var _requests := {}    # used as a set: one entry per reason, so repeated requests don't stack

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func request(reason: StringName) -> void:
	_requests[reason] = true
	_apply()

func release(reason: StringName) -> void:
	_requests.erase(reason)
	_apply()

func is_requested(reason: StringName) -> bool:
	return _requests.has(reason)

func _apply() -> void:
	var paused := not _requests.is_empty()
	if get_tree().paused != paused:
		get_tree().paused = paused
		pause_changed.emit(paused)
