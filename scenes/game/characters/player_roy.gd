extends BasePlayer

const BOMB_PULSES := 3
const BOMB_PULSE_INTERVAL := 1.0

@onready var roy_bomb_sfx : AudioStream = preload("res://assets/sfx/roy_bomb.wav")

func _initialize_guns() -> void:
	super()
	var b = bomb_spawner as BulletSpawner2D
	b.spawn_data.scale_in_from = 0.3
	b.spawn_data.scale_in_sec = 1.0
	
func _bomb():
	if not can_bomb():
		return
	super()                                 # spends the bomb, invulnerability, spell card, bullet clear
	for i in BOMB_PULSES:
		if not is_inside_tree() or _dead_anim:
			return                          # player removed or dying mid-sequence
		_bomb_pulse()
		if i < BOMB_PULSES - 1:
			await get_tree().create_timer(BOMB_PULSE_INTERVAL, false).timeout   # false: pauses with the game

func _bomb_pulse() -> void:
	if stage_controller:
		stage_controller.shake_screen(0.5, 24.0)
	bomb_spawner.shoot_once()
	PointDrops.convert_bullets(self)
	AudioManager.play_sfx(roy_bomb_sfx)
	
func _focused() -> void:
	#for gun in guns:
		#var spawner = gun.spawner
		#if spawner.name.contains("SideGun2") and gun.enabled:
			#gun.enabled = false
			#spawner.set_shooting_enabled(false)
		#elif spawner.name.contains("SideGun1"):
			#spawner.set_pattern_source(PatternSpawner2D.PATTERN_FROM_HELPER_FAN)
			#spawner.set_helper_bullets_amount(2)
			#spawner.set_spawn_position_offset(Vector2(0, 0))
	pass

func _unfocused() -> void:
	#for gun in guns:
		#var spawner = gun.spawner
		#if spawner.name.contains("SideGun2") and not gun.enabled:
			#gun.enabled = true
			#spawner.set_shooting_enabled(true)
		#elif spawner.name.contains("SideGun1"):
			#spawner.set_pattern_source(PatternSpawner2D.PATTERN_FROM_HELPER_SCATTER)
			#spawner.set_helper_bullets_amount(1)
			#spawner.set_spawn_position_offset(Vector2(3, 10))
	pass

func _on_power_10():
	super()
	for gun in guns:
		var side_gun : PatternSpawner2D = gun.spawner
		if side_gun == null:
			return
		if side_gun.name.contains("SideGun"):
			side_gun.set_shoot_interval_sec(0.2)
		elif side_gun.name.contains("MiddleGun"):
			side_gun.set_helper_fan_spread(0.10)
			
func _on_power_25():
	super()
	for gun in guns:
		var side_gun : PatternSpawner2D = gun.spawner
		if side_gun == null:
			return
		if side_gun.name.contains("SideGun"):
			side_gun.set_shoot_interval_sec(0.16)
		elif side_gun.name.contains("MiddleGun"):
			side_gun.set_helper_fan_spread(0.15)

func _on_power_50():
	super()
	for gun in guns:
		var side_gun : PatternSpawner2D = gun.spawner
		if side_gun == null:
			return
		if side_gun.name.contains("MiddleGun"):
			side_gun.set_helper_fan_spread(0.20)

func _on_power_75():
	super()
	for gun in guns:
		var side_gun : PatternSpawner2D = gun.spawner
		if side_gun == null:
			return
		if side_gun.name.contains("SideGun"):
			side_gun.set_shoot_interval_sec(0.08)
		if side_gun.name.contains("MiddleGun"):
			side_gun.set_helper_fan_spread(0.25)
