class_name BlackHole
extends Area2D

# The black hole for gabriel_special_1.gd. It only pulls the player (the special does the
# pulling, using pull_velocity() below). This card's bullets turn towards it and are
# swallowed when they touch it: every swallowed bullet makes it bigger and its pull stronger,
# from min_scale/min_pull at 0 bullets up to max_scale/max_pull at bullets_to_max.
#
# Art and hitbox: add an AnimatedSprite2D and/or a CollisionShape2D as children in the
# editor and they are used as they are. If a child is missing, it is made here from the
# exports below (a circle of `radius`, an AnimatedSprite2D playing `sprite_frames`).
#
# The whole Area2D is scaled to grow/shrink, so the hitbox grows with the sprite.
# Positions are global: placed under a plain Node (like a health phase), it does not
# follow the boss (the special can move it, see its Black Hole exports).

signal opened
signal closed
signal bullet_consumed(total: int)

@export_group("Hitbox")
@export_range(1.0, 1000.0, 0.5, "suffix:px") var radius := 24.0   # only used when there is no CollisionShape2D child

@export_group("Sprite")
@export var sprite_frames: SpriteFrames                    # used when there is no AnimatedSprite2D child (or to replace its frames)
@export var animation: StringName = &"default"
@export var sprite_scale := Vector2.ONE
@export_range(-1080.0, 1080.0, 1.0, "suffix:deg/s") var spin_speed := 90.0   # spins the sprite only

@export_group("Size")
@export_range(0.05, 10.0, 0.05) var min_scale := 1.0      # size with 0 bullets swallowed
@export_range(0.05, 10.0, 0.05) var max_scale := 3.0      # size at bullets_to_max
@export_range(1, 5000) var bullets_to_max := 150           # bullets it takes to reach max size and pull
@export_range(0.1, 50.0, 0.1) var grow_speed := 4.0       # how fast the size catches up after a swallow (higher = snappier)
@export_range(0.0, 0.5, 0.01) var pulse_amount := 0.06     # breathing while open (0 = off)
@export_range(0.1, 10.0, 0.1, "suffix:s") var pulse_period := 0.8

@export_group("Appear / Vanish")
@export_range(0.0, 5.0, 0.05, "suffix:s") var appear_time := 0.6
@export_range(0.0, 5.0, 0.05, "suffix:s") var vanish_time := 0.5
@export var appear_transition := Tween.TRANS_BACK
@export var vanish_transition := Tween.TRANS_BACK

@export_group("Pull")
@export_range(0.0, 2000.0, 1.0, "suffix:px/s") var min_pull := 40.0    # pull on the player with 0 bullets swallowed
@export_range(0.0, 2000.0, 1.0, "suffix:px/s") var max_pull := 160.0   # pull at bullets_to_max
@export_range(0.0, 3000.0, 1.0, "suffix:px") var pull_radius := 0.0    # 0 = pulls anywhere on screen
@export var pull_falloff := false                                       # with pull_radius: weaker the further away
@export_range(0.0, 100.0, 0.5, "suffix:px") var dead_zone := 6.0       # stops pulling this close to the center (no jitter)

const _CLOSED_SCALE := 0.01      # never 0: a zero-scale Area2D gives physics a degenerate transform

var sprite: AnimatedSprite2D
var shape: CollisionShape2D
var is_open := false
var consumed_count := 0
var growth := 0.0                # 0 .. 1, consumed_count / bullets_to_max
var _size := 1.0                 # eased size, follows growth
var _appear := 0.0               # 0 .. 1, tweened by open() / close()
var _pulse_time := 0.0
var _tween: Tween

func _ready() -> void:
	monitoring = false                       # bullets detect the hole, the hole detects nothing
	monitorable = true
	_find_or_make_children()
	_set_closed_state()

func _find_or_make_children() -> void:
	for c in get_children():
		if sprite == null and c is AnimatedSprite2D:
			sprite = c
		elif shape == null and c is CollisionShape2D:
			shape = c
	if shape == null:
		shape = CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = radius
		shape.shape = circle
		add_child(shape)
	if sprite == null and sprite_frames:
		sprite = AnimatedSprite2D.new()
		add_child(sprite)
	if sprite:
		if sprite_frames:
			sprite.sprite_frames = sprite_frames
		sprite.scale = sprite_scale

func _play_sprite() -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	if sprite.sprite_frames.has_animation(animation):
		sprite.play(animation)
	else:
		sprite.play()

func _process(delta: float) -> void:
	var target := lerpf(min_scale, max_scale, growth)
	_size = lerpf(_size, target, 1.0 - exp(-grow_speed * delta))
	var pulse := 1.0
	if pulse_amount > 0.0 and is_open:
		_pulse_time += delta
		pulse += pulse_amount * sin(TAU * _pulse_time / pulse_period)
	scale = Vector2.ONE * maxf(_size * _appear * pulse, _CLOSED_SCALE)
	if sprite and spin_speed != 0.0:
		sprite.rotation += deg_to_rad(spin_speed) * delta

# layer: the physics layer bits to sit on while open, so this card's bullets can hit it.
func open(layer: int) -> Tween:
	add_to_group(&"black_hole")
	_kill_tween()
	is_open = true
	consumed_count = 0
	growth = 0.0
	_size = min_scale
	_appear = 0.0
	_pulse_time = 0.0
	visible = true
	set_process(true)
	set_deferred(&"collision_layer", layer)
	_play_sprite()
	_tween = create_tween()
	_tween.tween_property(self, ^"_appear", 1.0, maxf(appear_time, 0.001)) \
		.set_trans(appear_transition).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(opened.emit)
	return _tween

func close() -> Tween:
	remove_from_group(&"black_hole")
	_kill_tween()
	is_open = false
	set_deferred(&"collision_layer", 0)      # stop swallowing at once, then shrink
	_tween = create_tween()
	_tween.tween_property(self, ^"_appear", 0.0, maxf(vanish_time, 0.001)) \
		.set_trans(vanish_transition).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_set_closed_state)
	_tween.tween_callback(closed.emit)
	return _tween

# Hide right away, no animation (scene reset).
func close_now() -> void:
	_kill_tween()
	is_open = false
	_set_closed_state()

func consume(amount := 1) -> void:
	consumed_count += amount
	growth = clampf(float(consumed_count) / float(maxi(bullets_to_max, 1)), 0.0, 1.0)
	bullet_consumed.emit(consumed_count)

# Current pull in px/s: grows with swallowed bullets, and fades in/out with the hole.
func pull_strength() -> float:
	return lerpf(min_pull, max_pull, growth) * clampf(_appear, 0.0, 1.0)

# Velocity (px/s) the hole pulls something at `pos` with. ZERO when out of range or at the center.
func pull_velocity(pos: Vector2) -> Vector2:
	if not is_open and _appear <= 0.0:
		return Vector2.ZERO
	var to_center := global_position - pos
	var dist := to_center.length()
	if dist <= dead_zone:
		return Vector2.ZERO
	var strength := pull_strength()
	if pull_radius > 0.0:
		if dist > pull_radius:
			return Vector2.ZERO
		if pull_falloff:
			strength *= 1.0 - dist / pull_radius
	return to_center / dist * strength

func _set_closed_state() -> void:
	set_deferred(&"collision_layer", 0)
	collision_mask = 0
	_appear = 0.0
	scale = Vector2.ONE * _CLOSED_SCALE
	visible = false
	set_process(false)
	if sprite:
		sprite.stop()

func _kill_tween() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = null
