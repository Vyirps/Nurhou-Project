class_name BulletPortal
extends Area2D

# One end of a bullet portal (used by kurei_special.gd). A "From" portal sits on the
# portal physics layer while open, so enemy bullets that have that layer in their mask
# report a hit on it; a "To" portal never has a layer, so nothing ever hits it and bullets
# can't go back the other way.
#
# Art and hitbox: add an AnimatedSprite2D and/or a CollisionShape2D as children in the
# editor and they are used as they are. If a child is missing, it is made here from the
# exports below (a circle of `radius`, an AnimatedSprite2D playing `sprite_frames`).
#
# The whole Area2D is scaled to grow/shrink, so the hitbox grows with the sprite.
# Positions are global: placed under a plain Node (like a health phase), it does not
# follow the boss.

signal opened
signal closed

@export_group("Hitbox")
@export_range(1.0, 1000.0, 0.5, "suffix:px") var radius := 32.0   # only used when there is no CollisionShape2D child

@export_group("Sprite")
@export var sprite_frames: SpriteFrames                    # used when there is no AnimatedSprite2D child (or to replace its frames)
@export var animation: StringName = &"default"
@export var sprite_scale := Vector2.ONE
@export_range(-1080.0, 1080.0, 1.0, "suffix:deg/s") var spin_speed := 0.0   # spins the sprite only, not the portal

@export_group("Grow / Shrink")
@export_range(0.05, 10.0, 0.05) var open_scale := 1.0      # scale when fully open
@export_range(0.0, 5.0, 0.05, "suffix:s") var grow_time := 0.4
@export_range(0.0, 5.0, 0.05, "suffix:s") var shrink_time := 0.3
@export var grow_transition := Tween.TRANS_BACK
@export var shrink_transition := Tween.TRANS_BACK
@export_range(0.0, 0.5, 0.01) var pulse_amount := 0.05     # gentle breathing while open (0 = off)
@export_range(0.1, 10.0, 0.1, "suffix:s") var pulse_period := 1.2

const _CLOSED_SCALE := 0.01      # never 0: a zero-scale Area2D gives physics a degenerate transform

var sprite: AnimatedSprite2D
var shape: CollisionShape2D
var is_open := false
var _tween: Tween
var _pulse_tween: Tween

func _ready() -> void:
	add_to_group(&"bullet_portal")          # stage_controller ignores hits on these
	monitoring = false                       # bullets detect the portal, the portal detects nothing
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
		if sprite.sprite_frames and sprite.sprite_frames.has_animation(animation):
			sprite.play(animation)
		elif sprite.sprite_frames:
			sprite.play()

func _process(delta: float) -> void:
	if sprite and spin_speed != 0.0:
		sprite.rotation += deg_to_rad(spin_speed) * delta

# layer: the physics layer bits to sit on while open (0 for a "To" portal).
func open(layer: int = 0) -> Tween:
	_kill_tweens()
	is_open = true
	visible = true
	set_process(true)
	set_deferred(&"collision_layer", layer)
	if sprite:
		sprite.play()
	_tween = create_tween()
	_tween.tween_property(self, ^"scale", Vector2.ONE * open_scale, maxf(grow_time, 0.001)) \
		.set_trans(grow_transition).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(_start_pulse)
	_tween.tween_callback(opened.emit)
	return _tween

func close() -> Tween:
	_kill_tweens()
	is_open = false
	set_deferred(&"collision_layer", 0)      # stop teleporting at once, then shrink
	_tween = create_tween()
	_tween.tween_property(self, ^"scale", Vector2.ONE * _CLOSED_SCALE, maxf(shrink_time, 0.001)) \
		.set_trans(shrink_transition).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_set_closed_state)
	_tween.tween_callback(closed.emit)
	return _tween

# Hide right away, no animation (spell card ended, scene reset).
func close_now() -> void:
	_kill_tweens()
	is_open = false
	_set_closed_state()

func _set_closed_state() -> void:
	set_deferred(&"collision_layer", 0)
	collision_mask = 0
	scale = Vector2.ONE * _CLOSED_SCALE
	visible = false
	set_process(false)
	if sprite:
		sprite.stop()

func _start_pulse() -> void:
	if pulse_amount <= 0.0 or not is_open:
		return
	_pulse_tween = create_tween().set_loops()
	var half := pulse_period * 0.5
	_pulse_tween.tween_property(self, ^"scale", Vector2.ONE * open_scale * (1.0 + pulse_amount), half) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pulse_tween.tween_property(self, ^"scale", Vector2.ONE * open_scale, half) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _kill_tweens() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	if _pulse_tween and _pulse_tween.is_valid():
		_pulse_tween.kill()
	_tween = null
	_pulse_tween = null
