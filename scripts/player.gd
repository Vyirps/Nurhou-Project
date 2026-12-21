@abstract
class_name BasePlayer
extends CharacterBody2D

enum PowerState { START, LOW, MEDIUM, HIGH, MEDIUM_HIGH, MAX }

signal died
signal hit
signal bomb
signal lives_changed(value: int)
signal bombs_changed(value: int)
signal power_changed(value: int, max_value: int)
signal graze_changed(value: int)
signal spell_card_cast(image: Texture2D, title: String)
signal full_power

const FADE_TIME := 0.15
const DEATH_TIME := 0.5
const SPRITE_SCALE := Vector2(1.4, 1.2)
const DEATH_SCALE := Vector2(0.0, 3.0)
const FLICKER_STEP := 0.08
const SPAWN_POSITION := Vector2(384, 800)
const POWER_LOSS_FRACTION := 0.1

@onready var sprite: Sprite2D = $Sprite2D

@export var guns : Array[GunSlot]

@export_group("Spell Card")
@export var bomb_spawner : PatternSpawner2D
@export var spell_card_image : Texture2D
@export var spell_card_name : String

@export_group("Attributes")
@export var move_speed := 300.0
@export var focus_speed := 150.0
@export var base_damage := 5
@export var bomb_damage := 500

@export_group("Options")
## Side gun orbs (PlayerOrb children of this player). They fire with the main shot.
@export var orbs: Array[PlayerOrb]
## How fast focus_amount moves between 0 and 1 (1 / this = seconds for a full swing).
@export var focus_transition_speed := 6.0

@onready var death_sfx : AudioStream = preload("res://assets/sfx/player_death.wav")
@onready var spell_card_sfx : AudioStream = preload("res://assets/sfx/spell_card.wav")
@onready var powerup_sfx : AudioStream = preload("res://assets/sfx/powerup.wav")
@onready var panel_hitbox: CanvasItem = $Circle/PanelHitbox

@abstract func _focused() -> void
@abstract func _unfocused() -> void

var stage_controller: StageController   # set by StageController.start(), used for screen shake
var bullet_damage: BulletDamage
var bomb_bullet_damage: BulletDamage
var focused := false
var focus_amount := 0.0     # 0 unfocused .. 1 focused, eased by focus_transition_speed; orbs read it
var max_power = 125
var graze := 0
var invulnerable := false
var _dead_anim := false     # true while the death animation plays
var _respawn_anim := false  # true while the sprite scales back in after respawning
var invulnerability_sec := 3.0
var bombs: int = Settings.initial_bombs
var power := 0
var health: int = Settings.initial_health
var damage := base_damage
var power_state := PowerState.START
var abilities: Array[Dictionary] = [
	{"action": &"bomb", "cooldown": 3.0, "remaining": 0.0},
]
var _focus_held := false
var _fade_tween: Tween
var _sprite_tween: Tween
var _enable_guns := false
var time_scale := 1.0       # 1 = normal, 0 = frozen; set by time slow / time stop effects (not Engine.time_scale)

# ---------- passive skill hooks ----------
# Movement multipliers keyed by whoever set them (e.g. a passive skill), multiplied together.
var _speed_mods := {}
# func(amount: int, target: Node, at: Vector2) -> int. Run on every shot bullet that hits an enemy or boss.
var hit_damage_mods: Array[Callable] = []
# func(info: Dictionary) -> bool. Run before the player takes a hit; returning true cancels the hit.
# info may hold "volley" + "bullet_index" (bullet hits) or "laser" (laser hits); it can be empty.
var hit_guards: Array[Callable] = []

func _ready()->void:
	bomb_bullet_damage = BulletDamage.new()
	bomb_bullet_damage.amount = bomb_damage
	add_to_group(&"player")
	power_state = _state_for_power()
	_register_orb_guns()
	_apply_power_state(power_state)
	_initialize_guns()
	panel_hitbox.modulate.a = 0.0

# Give each orb's spawner a GunSlot so it shares the main shot's input, damage, collision setup and enable_guns().
func _register_orb_guns() -> void:
	guns = guns.duplicate()     # don't grow the array stored in the scene
	for orb in orbs:
		if orb == null or orb.spawner == null:
			continue
		if guns.any(func(g: GunSlot) -> bool: return g != null and g.spawner == orb.spawner):
			continue                # already has a GunSlot (e.g. an auto gun): a second one would tie it to the shoot button
		var slot := GunSlot.new()
		slot.name = "OrbSlot_%s" % orb.name
		slot.spawner = orb.spawner
		add_child(slot)
		guns.append(slot)

func _initialize_guns() -> void:
	_apply_damage(base_damage)
	_enable_sidegun(false)
	if bomb_spawner is BulletSpawner2D:
		bomb_spawner.spawn_data.shared_bullets_custom_data = bomb_bullet_damage
		bomb_spawner.spawn_data.collision_layer = 0
		bomb_spawner.spawn_data.collision_mask = GLOBALS.ENEMY_LAYER
		bomb_spawner.spawn_data.max_life_time = 30
	elif bomb_spawner is LaserSpawner2D:
		bomb_spawner.laser_data.collision_mask = GLOBALS.ENEMY_LAYER
		if not bomb_spawner.laser_fired.is_connected(_on_player_laser_bomb_fired):
			bomb_spawner.laser_fired.connect(_on_player_laser_bomb_fired)
			
	for gun in guns:
		if gun.spawner is BulletSpawner2D:
			var b = gun.spawner as BulletSpawner2D
			b.spawn_data.collision_layer = 0
			b.spawn_data.collision_mask = GLOBALS.ENEMY_LAYER
		elif gun.spawner is LaserSpawner2D:
			var b = gun.spawner as LaserSpawner2D
			b.laser_data.collision_mask = GLOBALS.ENEMY_LAYER
		if gun.spawner.name.contains("MiddleGun"):
			gun.spawner.add_to_group(&"player_gun")
	bomb_spawner.set_shooting_enabled(false)
	if power_state != PowerState.START:
		_unfocused()
	
func _physics_process(delta: float) -> void:
	var _delta := delta * time_scale
	if invulnerable:
		invulnerability_sec -= _delta
		if invulnerability_sec <= 0.0:
			invulnerability_sec = 0.0
			invulnerable = false
	
	if _dead_anim:
		return
		
	if _enable_guns:	
		for a in abilities:
			a.remaining = maxf(a.remaining - _delta, 0.0)
			if a.action == &"bomb" and not can_bomb():
				continue                    # don't burn the cooldown on a blocked bomb
			if Input.is_action_just_pressed(a.action) and a.remaining <= 0.0:
				a.remaining = a.cooldown
				_use_ability(a.action)
			
	var direction := Vector2(
		Input.get_axis("ui_left", "ui_right"),
		Input.get_axis("ui_up", "ui_down")
	)
	for gun in guns:
		if not gun.auto and gun.enabled:
				gun.spawner.set_shooting_enabled(GLOBALS.IS_TRYING_TO_SHOOT)

	direction = direction.normalized()

	var current_speed := move_speed
	var focus := Input.is_action_pressed(&"focus")
	
	if focus:
		current_speed = focus_speed
		if not focused:
			focused = true
			_focused()
	else:
		if focused:
			focused = false
			_unfocused()
	
	focus_amount = move_toward(focus_amount, 1.0 if focus else 0.0, focus_transition_speed * _delta)

	if focus != _focus_held:
		_focus_held = focus
		_fade_hitbox(1.0 if focus else 0.0)

	velocity = direction * current_speed * get_speed_multiplier() * time_scale
	move_and_slide()
	
func set_speed_modifier(source: Object, multiplier: float) -> void:
	_speed_mods[source.get_instance_id()] = maxf(multiplier, 0.0)

func clear_speed_modifier(source: Object) -> void:
	_speed_mods.erase(source.get_instance_id())

func get_speed_multiplier() -> float:
	var m := 1.0
	for v in _speed_mods.values():
		m *= v
	return m

# Damage one of the player's bullets deals to `target`, after passives (e.g. crits) change it.
func modify_hit_damage(amount: int, target: Node, at: Vector2) -> int:
	for mod in hit_damage_mods:
		if mod.is_valid():
			amount = mod.call(amount, target, at)
	return amount

func add_graze(n := 1) -> void:
	graze += n
	graze_changed.emit(graze)
	
# Extra life / bomb from drops or score extends. Returns false (nothing gained) when already at the cap.
func add_life(max_lives: int) -> bool:
	if health < 0 or health >= max_lives:    # < 0 = already game over
		return false
	health += 1
	lives_changed.emit(health)
	return true

func add_bomb(max_bombs: int) -> bool:
	if bombs >= max_bombs:
		return false
	bombs += 1
	bombs_changed.emit(bombs)
	return true

func enable_guns(enable: bool) -> void:
	_enable_guns = enable
	for gun in guns:
		gun.spawner.process_mode = Node.PROCESS_MODE_DISABLED if not enable else Node.PROCESS_MODE_INHERIT
	
func _fade_hitbox(target: float) -> void:
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()

	var current := panel_hitbox.modulate.a
	var duration := FADE_TIME * absf(target - current)   # shorter when it only has a bit left to go
	if duration <= 0.0:
		return

	_fade_tween = create_tween()
	_fade_tween.tween_property(panel_hitbox, "modulate:a", target, duration)

func _use_ability(action: StringName) -> void:
	match action:
		&"bomb": _bomb()

# No bombing while out of bombs or while the death / respawn scale animation plays
# (bombing starts a flicker tween that would kill the scale tween mid-way).
func can_bomb() -> bool:
	return bombs > 0 and not _dead_anim and not _respawn_anim

func _bomb():
	if not can_bomb():
		return
	
	PointDrops.convert_bullets(self)
	_start_invulnerability(3)
	_start_flicker(invulnerability_sec)
	bombs -= 1
	spell_card_cast.emit(spell_card_image, spell_card_name)
	bombs_changed.emit(bombs)
	AudioManager.play_sfx(spell_card_sfx)
	
func _change_power(amount: int) -> void:
	var old := power
	power = clampi(power + amount, 0, max_power)
	if power == old:
		return
	power_changed.emit(power, max_power)
	var new_state := _state_for_power()
	if power_state != new_state:
		if new_state > power_state:
			AudioManager.play_sfx(powerup_sfx)       # every power level gained (10/25/50/75/100%), not on loss
		power_state = new_state
		_apply_power_state(new_state)
	if power == max_power and old < max_power:
		full_power.emit()
		PointDrops.convert_bullets(self)

func _state_for_power() -> PowerState:
	if power * 100 >= max_power * 100: return PowerState.MAX
	if power * 100 >= max_power * 75:  return PowerState.MEDIUM_HIGH
	if power * 100 >= max_power * 50:  return PowerState.HIGH
	if power * 100 >= max_power * 25:  return PowerState.MEDIUM
	if power * 100 >= max_power * 10:  return PowerState.LOW
	return PowerState.START

func _apply_power_state(state: PowerState) -> void:
	damage = base_damage  
	match state:
		PowerState.START:
			_on_power_0()
		PowerState.LOW:
			_on_power_10()
		PowerState.MEDIUM:
			_on_power_25()
		PowerState.HIGH:
			_on_power_50()
		PowerState.MEDIUM_HIGH:
			_on_power_75()
		PowerState.MAX:
			_on_power_100()

func _on_power_0():
	_change_bullet_amount(1)
	_enable_sidegun(false)
				
func _on_power_10():
	_enable_sidegun(true)
	
func _on_power_25():
	_change_bullet_amount(2)

func _on_power_50():
	_change_bullet_amount(3)

func _on_power_75():
	_change_bullet_amount(4)
	pass
	
func _on_power_100():
	_apply_damage(base_damage * 2)
			
func _change_bullet_amount(amount: int):
	for gun in guns:
		var middle_gun : PatternSpawner2D = gun.spawner
		if middle_gun != null and middle_gun.name == "MiddleGun":
			middle_gun.set_helper_bullets_amount(amount)		

func _apply_damage(new_damage: int) -> void:
	damage = new_damage
	var dmg := BulletDamage.new()
	dmg.amount = damage
	bullet_damage = dmg                      # the one source for bullets and lasers
	for g in guns:
		var spawner := g.spawner
		if spawner is BulletSpawner2D:
			var data := spawner.spawn_data.duplicate() as BulletVolleyData2D
			data.shared_bullets_custom_data = dmg
			spawner.spawn_data = data
		elif spawner is LaserSpawner2D:
			if not spawner.laser_fired.is_connected(_on_player_laser_fired):
				spawner.laser_fired.connect(_on_player_laser_fired)

func _on_player_laser_fired(laser: LaserVolley2D, _shot_index: int) -> void:
	laser.set_custom_data(bullet_damage)

func _on_player_laser_bomb_fired(laser: LaserVolley2D, _shot_index: int) -> void:
	laser.set_custom_data(bomb_bullet_damage)
	
func _enable_sidegun(_enable : bool):
	for orb in orbs:
		orb._sprite.visible = _enable
	for gun in guns:
		var side_gun : PatternSpawner2D = gun.spawner
		if side_gun != null and side_gun.name.contains("SideGun"):
			gun.enabled = _enable
			side_gun.set_shooting_enabled(_enable)

func take_damage(_amount: int = 1, _element: StringName = &"", info: Dictionary = {}) -> void:
	if invulnerable or _dead_anim or Settings.invincible:   # Options > Invincible: Yes
		return
	for guard in hit_guards:
		if guard.is_valid() and guard.call(info):
			return                                   # a passive (dodge, vest, ...) cancelled the hit
	AudioManager.play_sfx(death_sfx)
	_drop_power_on_death()
	
	_dead_anim = true
	invulnerable = true          # block further hits while the animation plays
	play_death_animation()
	enable_guns(false)
	PointDrops.clear_all_bullets()
	
	await _sprite_tween.finished
	_dead_anim = false
	health -= 1
	hit.emit()
	lives_changed.emit(health)

	if health < 0:
		invulnerable = false
		died.emit()
		return

	respawn()

# refill_bombs: true after a death (bombs go back to Settings.initial_bombs); the stage
# controller passes false at the start of each stage so the bomb count carries over.
func respawn(refill_bombs := true) -> void:
	if refill_bombs:
		bombs = Settings.initial_bombs
	bombs_changed.emit(bombs)
	global_position = SPAWN_POSITION
	_start_invulnerability(3)                    # sets invulnerable = true and counts down
	play_respawn_animation(invulnerability_sec)  # the flicker lasts the whole invulnerability
	enable_guns(true)

func play_respawn_animation(invulnerable_time: float) -> void:
	_kill_sprite_tween()
	sprite.show()
	sprite.scale = DEATH_SCALE
	sprite.modulate.a = 0.0
	_respawn_anim = true

	_sprite_tween = create_tween()
	_sprite_tween.set_parallel()
	_sprite_tween.tween_property(sprite, "scale", SPRITE_SCALE, DEATH_TIME)     # reverse of the death scale
	_sprite_tween.tween_property(sprite, "modulate:a", 1.0, DEATH_TIME)
	_sprite_tween.chain().tween_callback(_end_respawn_animation.bind(invulnerable_time))

func _end_respawn_animation(invulnerable_time: float) -> void:
	_respawn_anim = false
	_start_flicker(invulnerable_time)
	
func play_death_animation() -> void:
	_kill_sprite_tween()
	_sprite_tween = create_tween()
	_sprite_tween.set_parallel()
	_sprite_tween.tween_property(sprite, "scale", DEATH_SCALE, DEATH_TIME)
	_sprite_tween.tween_property(sprite, "modulate:a", 0.0, DEATH_TIME)

func _start_flicker(duration: float) -> void:
	if duration <= 0.0:
		return
	_kill_sprite_tween()
	_sprite_tween = create_tween()
	var flashes := int(duration / FLICKER_STEP)
	for i in flashes:
		_sprite_tween.tween_property(sprite, "modulate:a", 0.25 if i % 2 == 0 else 1.0, 0.0)
		_sprite_tween.tween_interval(FLICKER_STEP)
	_sprite_tween.tween_property(sprite, "modulate:a", 1.0, 0.0)   # always end fully visible

func _kill_sprite_tween() -> void:
	_respawn_anim = false        # any replaced tween ends the respawn animation (never leave bombing locked)
	if _sprite_tween and _sprite_tween.is_valid():
		_sprite_tween.kill()

func _drop_power_on_death() -> void:
	if power <= 0:
		return
	var lost := ceili(power * POWER_LOSS_FRACTION)      # at least 1 whenever there is any power
	_change_power(-lost)
	PointDrops.queue_drop(Boss.CENTER_POSITION, Vector2i(lost, lost), Vector2i(0, 0))
	
func _start_invulnerability(duration := -1.0) -> void:
	var time := invulnerability_sec if duration < 0.0 else duration
	invulnerable = true
	invulnerability_sec = time
		
