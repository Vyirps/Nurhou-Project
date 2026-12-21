extends AbilitySkill

var _fade_tween: Tween

func activate() -> void:
	var dir := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	if dir == Vector2.ZERO:
		dir = Vector2.UP
	# Move with collision so the Boundaries walls stop the dash, the same way
	# they stop normal movement. Slide along a wall instead of stopping dead.
	var motion := dir.normalized() * get_value(&"distance")
	for i in 2:
		var hit := player.move_and_collide(motion)
		if hit == null:
			break
		motion = hit.get_remainder().slide(hit.get_normal())
	var invincibility := get_value(&"invincibility")
	player._start_invulnerability(invincibility)
	_show_half_alpha(invincibility)

# Half transparent while the dash's invincibility lasts. Uses self_modulate so
# it stacks with the player's flicker/death tweens, which animate modulate.
func _show_half_alpha(duration: float) -> void:
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()
	player.sprite.self_modulate.a = 0.5
	_fade_tween = player.create_tween()
	_fade_tween.tween_interval(duration)
	_fade_tween.tween_property(player.sprite, "self_modulate:a", 1.0, 0.0)
