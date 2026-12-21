extends BasePlayer

const BOMB_DURATION := 5.0          # invulnerability + slowdown length
const BOMB_PULSE_INTERVAL := 1.0    # bullets turn into points this often during the bomb
const BOMB_SPEED_MULT := 0.1        # movement while the bomb lasts
const SIDE_LASER_WIDTH_LOW := 10.0  # power 10 .. 49
const SIDE_LASER_WIDTH_HIGH := 20.0 # power 50 and up

@onready var roy_bomb_sfx : AudioStream = preload("res://assets/characters/marisa/bomb.wav")

var _bomb_id := 0                   # bumps on each bomb so an older bomb's timers stop

func _initialize_guns() -> void:
	super()
	if bomb_spawner is BulletSpawner2D:
		var b := bomb_spawner as BulletSpawner2D
		b.spawn_data.scale_in_from = 0.3
		b.spawn_data.scale_in_sec = 1.0

func _bomb():
	if not can_bomb():
		return
	super()                                 # spends the bomb, spell card, first bullet conversion
	_bomb_id += 1
	var id := _bomb_id
	_start_invulnerability(BOMB_DURATION)
	_start_flicker(BOMB_DURATION)
	set_speed_modifier(self, BOMB_SPEED_MULT)
	if stage_controller:
		stage_controller.shake_screen(5, 24.0)
	bomb_spawner.shoot_once()               # one laser per bomb
	AudioManager.play_sfx(roy_bomb_sfx)

	# super() already converted at 0 s; convert again at 1, 2, 3 and 4 s.
	var elapsed := 0.0
	while elapsed + BOMB_PULSE_INTERVAL < BOMB_DURATION:
		await get_tree().create_timer(BOMB_PULSE_INTERVAL, false).timeout   # false: pauses with the game
		elapsed += BOMB_PULSE_INTERVAL
		if not is_inside_tree() or _dead_anim or id != _bomb_id:
			break                           # dying, removed, or a newer bomb took over
		PointDrops.convert_bullets(self)

	var left := BOMB_DURATION - elapsed
	if left > 0.0 and is_inside_tree() and not _dead_anim and id == _bomb_id:
		await get_tree().create_timer(left, false).timeout
	if id == _bomb_id:
		clear_speed_modifier(self)

func take_damage(amount: int = 1, element: StringName = &"", info: Dictionary = {}) -> void:
	if not invulnerable and not _dead_anim:
		_bomb_id += 1                       # a hit ends any running bomb sequence
		clear_speed_modifier(self)
	super(amount, element, info)
	
func _apply_power_state(state: PowerState) -> void:
	super(state)
	if state == PowerState.START:
		return
	var width := SIDE_LASER_WIDTH_HIGH if state >= PowerState.HIGH else SIDE_LASER_WIDTH_LOW
	for gun in guns:
		var side_gun := gun.spawner as LaserSpawner2D
		if side_gun == null or not side_gun.name.contains("SideGun"):
			continue
		var data := side_gun.laser_data.duplicate() as LaserData2D   # don't edit the scene's shared resource
		data.width = width
		side_gun.laser_data = data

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
		elif side_gun.name.contains("MiddleGun"):
			side_gun.set_helper_fan_spread(0.10)
			
func _on_power_25():
	super()
	for gun in guns:
		var side_gun : PatternSpawner2D = gun.spawner
		if side_gun == null:
			return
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
		if side_gun.name.contains("MiddleGun"):
			side_gun.set_helper_fan_spread(0.25)
