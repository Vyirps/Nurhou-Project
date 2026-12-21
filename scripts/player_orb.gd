class_name PlayerOrb
extends Node2D
## A side gun "option" that orbits the player.
## Add it as a child of the player scene, give it a Sprite2D and a BulletSpawner2D child,
## and add it to the player's Options > Orbs list. It fires together with the main shot.
##
## Position: the orb sits on an arc around the player. Angle and radius blend from the
## unfocused values to the focused values as the player's focus_amount goes 0 -> 1,
## so the orb swings along a curve instead of sliding diagonally.
## Angles are in degrees, measured from straight up, positive toward the player's right.
## Use the same numbers on both orbs and tick Mirrored on the left one.

## The gun. Left empty, the first BulletSpawner2D/LaserSpawner2D child is used.
@export var spawner: PatternSpawner2D
## Flip the arc to the player's left side.
@export var mirrored := false

@export_group("Arc")
@export var unfocused_radius := 40.0
@export var focused_radius := 30.0
@export_range(-180.0, 180.0, 0.5, "degrees") var unfocused_angle := 90.0
@export_range(-180.0, 180.0, 0.5, "degrees") var focused_angle := 20.0

@export_group("Look")
## Spins only the Sprite2D, never the orb, so the spawner's aim is untouched.
@export var sprite_spin_speed := 180.0
## Copy the player sprite's fade/flicker (death, respawn, invulnerability).
@export var match_player_fade := true

@onready var _sprite: Sprite2D = get_node_or_null(^"Sprite2D") as Sprite2D

var _player: BasePlayer

func _ready() -> void:
	_player = get_parent() as BasePlayer
	if spawner == null:
		for child in get_children():
			if child is PatternSpawner2D:
				spawner = child
				break
	if spawner == null:
		push_warning("%s has no spawner child" % name)
	_update_position()

func _physics_process(delta: float) -> void:
	_update_position()
	if _sprite and sprite_spin_speed != 0.0:
		_sprite.rotation += deg_to_rad(sprite_spin_speed) * delta
	if match_player_fade and _player and _player.sprite:
		modulate.a = _player.sprite.modulate.a

func _update_position() -> void:
	var t := 0.0
	if _player:
		t = smoothstep(0.0, 1.0, _player.focus_amount)
	var angle := deg_to_rad(lerpf(unfocused_angle, focused_angle, t))
	var radius := lerpf(unfocused_radius, focused_radius, t)
	var offset := Vector2(sin(angle), -cos(angle)) * radius
	if mirrored:
		offset.x = -offset.x
	position = offset
