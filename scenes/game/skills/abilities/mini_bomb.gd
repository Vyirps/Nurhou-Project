extends AbilitySkill
 
## Mini Bomb (ability)
## Fires `pulses` pulses, one every pulse_interval seconds (the first right away). Each pulse
## clears enemy bullets within `radius` of the player, shows an explosion in that circle,
## plays bomb_sfx at a low pitch, and shakes the screen a little if it cleared anything.
## Attribute: pulses.
 
@export var radius := 140.0
@export var pulse_interval := 1.0
@export var bomb_sfx: AudioStream = preload("res://assets/sfx/bomb.wav")
@export var sfx_pitch := 0.7
@export var sfx_volume_db := 0.0
@export var shake_duration := 0.2
@export var shake_strength := 6.0
@export var color := Color(86 / 255.0, 179 / 255.0, 211 / 255.0)   # SkillData.DEFENSE_COLOR
## Invulnerable for every pulse plus this many seconds after the last one.
@export var invulnerable_after := 0.5
## Flicker the player's sprite while invulnerable, like a bomb.
@export var flicker := true
 
var _rings: RingBursts
var _sfx: AudioStreamPlayer
var _run := 0
 
func _on_learned() -> void:
	_rings = RingBursts.new()
	add_child(_rings)
	_sfx = AudioStreamPlayer.new()
	_sfx.bus = &"SFX"
	add_child(_sfx)
 
func activate() -> void:
	_run += 1
	var run := _run
	var pulses := int(get_value(&"pulses"))
	_make_invulnerable(maxf(pulses - 1, 0) * pulse_interval + invulnerable_after)
	for i in pulses:
		if run != _run or not is_inside_tree():
			return
		_pulse()
		if i < pulses - 1:
			await get_tree().create_timer(pulse_interval, false).timeout   # false: pauses with the game
 
func _make_invulnerable(duration: float) -> void:
	if player._dead_anim:
		return
	if player.invulnerable and player.invulnerability_sec >= duration:
		return                                   # already covered for longer (respawn, bomb)
	player._start_invulnerability(duration)
	if flicker:
		player._start_flicker(duration)
 
func _pulse() -> void:
	var at := player.global_position
	var cleared := 0
	var factory := GLOBALS.BULLET_FACTORY
	if factory:
		# can_hit_mask = the player's layer: only bullets that can hurt the player.
		cleared = factory.get_bullet_positions_in_circle(at, radius, GLOBALS.PLAYER_LAYER).size()
		factory.clear_bullets_in_circle(at, radius, GLOBALS.PLAYER_LAYER)
	_rings.add(at, radius, color)
	if GLOBALS.EXPLOSION_CIRCLES:
		GLOBALS.EXPLOSION_CIRCLES.burst(at, 16, radius * 1.6, 5.0)
	if bomb_sfx:
		_sfx.stream = bomb_sfx
		_sfx.pitch_scale = sfx_pitch
		_sfx.volume_db = sfx_volume_db
		_sfx.play()
	if cleared > 0 and player.stage_controller:
		player.stage_controller.shake_screen(shake_duration, shake_strength)
 
 
# Expanding filled circle + ring, drawn in playfield coordinates where the pulse went off.
class RingBursts extends Node2D:
	const LIFETIME := 0.4
 
	var _items: Array[Dictionary] = []
 
	func _ready() -> void:
		top_level = true
		global_position = Vector2.ZERO
		z_index = 55
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat
		set_process(false)
 
	func add(pos: Vector2, radius: float, color: Color) -> void:
		_items.append({"pos": pos, "radius": radius, "color": color, "age": 0.0})
		set_process(true)
 
	func _process(delta: float) -> void:
		for i in range(_items.size() - 1, -1, -1):
			_items[i].age += delta
			if _items[i].age >= LIFETIME:
				_items.remove_at(i)
		if _items.is_empty():
			set_process(false)
		queue_redraw()
 
	func _draw() -> void:
		for it in _items:
			var t: float = it.age / LIFETIME
			var e := 1.0 - (1.0 - t) * (1.0 - t)          # ease out
			var r: float = it.radius * lerpf(0.3, 1.0, e)
			var fill: Color = it.color
			fill.a = (1.0 - t) * 0.35
			draw_circle(it.pos, r, fill)
			var ring := Color(1, 1, 1, 1.0 - t)
			draw_arc(it.pos, r, 0.0, TAU, 48, ring, lerpf(4.0, 1.0, t))
 
