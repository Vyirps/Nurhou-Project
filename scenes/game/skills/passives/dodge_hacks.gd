extends Skill

## Dodge Hacks (passive)
## Each hit has a dodge % chance to do nothing. A dodge shows a small green burst on the player,
## plays dodge_sfx and clears enemy bullets (the ones that can hit the player) around the player.
## Attribute: dodge (%).

## Played on every dodge. Leave empty for no sound.
@export var dodge_sfx: AudioStream
@export var sfx_volume_db := 0.0
## Radius (px) of the enemy-bullet clear around the player on a dodge.
@export var clear_radius := 80.0
## Burst size (1 = an enemy death burst).
@export var burst_size := 1.0
## Short invincibility after a dodge, so the bullets and lasers still touching the player
## don't get a fresh roll every frame. 0 turns it off.
@export var dodge_grace := 0.25

func _on_learned() -> void:
	player.hit_guards.append(_on_player_hit)

func _on_removed() -> void:
	_unhook()

func _exit_tree() -> void:
	_unhook()

func _unhook() -> void:
	if player:
		player.hit_guards.erase(_on_player_hit)

func _on_player_hit(_info: Dictionary) -> bool:
	if randf() * 100.0 >= get_value(&"dodge"):
		return false
	var at := player.global_position
	if GLOBALS.DEATH_EFFECTS:
		GLOBALS.DEATH_EFFECTS.add_burst(at, SkillData.DODGE_COLOR, burst_size)
	if dodge_sfx:
		AudioManager.play_sfx(dodge_sfx, sfx_volume_db)
	if GLOBALS.BULLET_FACTORY:
		# can_hit_mask = the player's layer: only bullets that can hurt the player, never the player's own shots.
		GLOBALS.BULLET_FACTORY.clear_bullets_in_circle(at, clear_radius, GLOBALS.PLAYER_LAYER)
	if dodge_grace > 0.0:
		player._start_invulnerability(dodge_grace)
	return true
