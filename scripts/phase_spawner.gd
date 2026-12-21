class_name PhaseSpawner
extends Node

# When this spawner shoots. The numbers match the old true/false checkbox, so existing scenes keep their setting.
enum WhenMoving { TRUE = 1, FALSE = 0, BOTH = 2 }
# How aim_at_player aims.
enum AimMode {
	EACH_BULLET,     # every bullet starts flying straight at the player (like homing, but only at spawn)
	WHOLE_PATTERN,   # the pattern keeps its shape and is turned so it faces the player
}
# Where the spawner is put.
enum Placement {
	SCENE_POSITION,  # left where it is in the scene, untouched (moves with the boss if it is the boss's child)
	RANDOM_IN_RECT,  # random point inside the rectangle below (like RectTarget)
	AROUND_PLAYER,   # random point in a ring around the player
}
# When a new random spot is picked.
enum Reposition {
	ONCE,            # once, when the health phase starts
	EACH_START,      # every time the spawner starts shooting (each move/stay switch of the boss)
	EACH_SHOT,       # before every shot
}

@export var when_moving : WhenMoving = WhenMoving.FALSE   # TRUE: only while moving, FALSE: only while staying, BOTH: always
@export var spawner : PatternSpawner2D

@export_group("Placement")
## Scene Position: the spawner is left where it is in the scene (old behaviour).
## Random In Rect / Around Player: the spawner is moved to a random spot and then stays
## there in the world, even if the boss keeps moving (no extra plain Node needed).
@export var placement : Placement = Placement.SCENE_POSITION
## When a new random spot is picked.
@export var reposition : Reposition = Reposition.ONCE
## Random In Rect: the area, in the same play-area coordinates as RectTarget.
@export var min_x := 0.0
@export var max_x := 100.0
@export var min_y := 0.0
@export var max_y := 100.0
## Around Player: distance from the player, picked between these two.
@export_range(0.0, 2000.0, 1.0, "suffix:px") var min_radius := 100.0
@export_range(0.0, 2000.0, 1.0, "suffix:px") var max_radius := 200.0
## Around Player: keep the spot inside the rectangle above (e.g. the play area).
@export var clamp_to_rect := false
## Around Player: only pick spots inside the visible play area, at least this far from
## its edges. Stops the spawner from ending up off-screen when the player is near an
## edge (for example right after respawning at the bottom). -1 turns this off.
@export_range(-1.0, 500.0, 1.0, "suffix:px") var screen_margin := 16.0

@export_group("Aim At Player")
## Aim at the player at the moment of firing. Bullets and lasers then fly straight:
## they do not home in afterward.
@export var aim_at_player := false
## Each Bullet: every bullet heads straight at the player from where it spawned.
## Whole Pattern: the pattern keeps its shape and turns to face the player.
## Lasers always use Whole Pattern.
@export var aim_mode : AimMode = AimMode.WHOLE_PATTERN
## Whole Pattern only: extra turn on top of the aim, in degrees. 0 means the pattern's
## front faces the player. For a Fan the front is its Direction Angle; for other
## patterns it is the right side (+X, the way it points with rotation 0).
@export_range(-180.0, 180.0, 1.0, "suffix:°") var aim_offset_deg := 0.0
## Whole Pattern only: ignore the spawner's Spin while aiming, so spin does not
## turn the pattern away from the player.
@export var aim_cancels_spin := true
## Group the player node is in.
@export var player_group : StringName = &"player"

var _player : Node2D
var _shooting := false

func _ready() -> void:
	# Run before the spawner in each physics frame, so a shot uses this frame's aim.
	process_physics_priority = -10
	set_physics_process(false)
	if spawner == null:
		return
	var place_each_shot := placement != Placement.SCENE_POSITION and reposition == Reposition.EACH_SHOT
	var per_bullet := aim_at_player and aim_mode == AimMode.EACH_BULLET and spawner is BulletSpawner2D
	var whole_pattern := aim_at_player and not per_bullet
	if per_bullet:
		_connect_any(&"volley_fired", "_on_volley_fired")
	if whole_pattern or place_each_shot:
		_connect_any(&"pre_shoot", "_on_pre_shoot")
	if not whole_pattern:
		return
	# A laser whose beam follows the spawner would sweep after the player if the spawner
	# kept turning, so those lasers are only aimed right before each shot.
	var keep_aiming := true
	if spawner is LaserSpawner2D:
		var laser_data : Resource = spawner.get(&"laser_data")
		if laser_data != null:
			keep_aiming = laser_data.get(&"follow_spawner") != true
	set_physics_process(keep_aiming)

func _physics_process(_delta: float) -> void:
	_aim_pattern()

# Connects a signal whatever its argument count, to <prefix><count> (e.g. _on_volley_fired2).
func _connect_any(sig_name: StringName, prefix: String) -> void:
	if not spawner.has_signal(sig_name):
		push_warning("%s: %s has no signal %s, cannot aim at the player" % [name, spawner.name, sig_name])
		return
	var arg_count := 0
	for sig in spawner.get_signal_list():
		if sig.name == String(sig_name):
			arg_count = sig.args.size()
			break
	var method := "%s%d" % [prefix, clampi(arg_count, 0, 4)]
	spawner.connect(sig_name, Callable(self, method))

# --- Placement ---------------------------------------------------------------

# Called by HealthPhase.activate() before the spawner is turned on.
func on_phase_activated() -> void:
	_shooting = true   # activate() turns the spawner on right after this
	place()

# Called by HealthPhase when the boss starts/stops moving. Picks a new spot when
# reposition is Each Start and the spawner goes from not shooting to shooting.
func set_shooting(enabled: bool) -> void:
	if enabled and not _shooting and reposition == Reposition.EACH_START:
		place()
	_shooting = enabled
	spawner.set_shooting_enabled(enabled)

## Moves the spawner to a new random spot (does nothing with Scene Position).
func place() -> void:
	if placement == Placement.SCENE_POSITION or spawner == null or not is_instance_valid(spawner):
		return
	var point : Vector2
	match placement:
		Placement.RANDOM_IN_RECT:
			point = _random_in_rect()
		Placement.AROUND_PLAYER:
			if _find_player() == null:
				return
			var r_min := minf(min_radius, max_radius)
			var r_max := maxf(min_radius, max_radius)
			# sqrt keeps the spots spread evenly over the ring instead of bunching near the middle.
			var area := _screen_area()
			# Try a few random spots and keep the first one on screen. If none fit
			# (the ring lies mostly off-screen), use the last one pushed back on screen.
			for i in 16:
				var r := sqrt(randf_range(r_min * r_min, r_max * r_max))
				point = _player.global_position + Vector2.from_angle(randf() * TAU) * r
				if not area.has_area() or area.has_point(point):
					break
			if area.has_area():
				point = point.clamp(area.position, area.end)
			if clamp_to_rect:
				point = Vector2(clampf(point.x, minf(min_x, max_x), maxf(min_x, max_x)),
						clampf(point.y, minf(min_y, max_y), maxf(min_y, max_y)))
	# top_level: the spawner ignores its parent's movement and stays at this spot.
	spawner.top_level = true
	spawner.global_position = point

# The visible play area in world coordinates, shrunk by screen_margin. Empty when turned off.
func _screen_area() -> Rect2:
	if screen_margin < 0.0 or not spawner.is_inside_tree():
		return Rect2()
	var area := spawner.get_canvas_transform().affine_inverse() * spawner.get_viewport_rect()
	return area.grow(-screen_margin)

func _random_in_rect() -> Vector2:
	return Vector2(randf_range(min_x, max_x), randf_range(min_y, max_y))

func _find_player() -> Node2D:
	if _player == null or not is_instance_valid(_player) or not _player.is_inside_tree():
		_player = get_tree().get_first_node_in_group(player_group) as Node2D
	return _player

# --- Whole pattern -----------------------------------------------------------

func _on_pre_shoot0() -> void: _before_shot()
func _on_pre_shoot1(_a) -> void: _before_shot()
func _on_pre_shoot2(_a, _b) -> void: _before_shot()
func _on_pre_shoot3(_a, _b, _c) -> void: _before_shot()
func _on_pre_shoot4(_a, _b, _c, _d) -> void: _before_shot()

func _before_shot() -> void:
	if reposition == Reposition.EACH_SHOT:
		place()
	if aim_at_player and not (aim_mode == AimMode.EACH_BULLET and spawner is BulletSpawner2D):
		_aim_pattern()

func _aim_pattern() -> void:
	if spawner == null or not is_instance_valid(spawner) or _find_player() == null:
		return
	var to_player := _player.global_position - spawner.global_position
	if to_player.length_squared() < 0.0001:
		return
	var angle := to_player.angle() + deg_to_rad(aim_offset_deg) - _pattern_forward()
	if aim_cancels_spin and spawner.get(&"spin_enabled") == true and spawner.has_method(&"get_spin_angle_deg"):
		angle -= deg_to_rad(spawner.call(&"get_spin_angle_deg"))
	spawner.global_rotation = angle

# The direction the pattern itself points at rotation 0, so that direction (not +X) is
# what gets turned toward the player. Fan: BlastBullets measures its Direction Angle the
# other way round from Godot (a Direction Angle of -90° points the fan down, toward
# +Y), so it is flipped here. Tested in game: using it unflipped aimed the fan away.
func _pattern_forward() -> float:
	if spawner.get(&"pattern_source") == BulletSpawner2D.PATTERN_FROM_HELPER_FAN:
		var a = spawner.get(&"helper_fan_direction_angle")
		if a != null:
			return -float(a)
	return 0.0

# --- Each bullet -------------------------------------------------------------

func _on_volley_fired0() -> void: pass
func _on_volley_fired1(a) -> void: _aim_volley([a])
func _on_volley_fired2(a, b) -> void: _aim_volley([a, b])
func _on_volley_fired3(a, b, c) -> void: _aim_volley([a, b, c])
func _on_volley_fired4(a, b, c, d) -> void: _aim_volley([a, b, c, d])

func _aim_volley(args: Array) -> void:
	if _find_player() == null:
		return
	for a in args:
		if a is BulletVolley2D:
			_call_all_bullets(a, &"all_bullets_set_direction_towards_node2d")
			_call_all_bullets(a, &"all_bullets_set_texture_rotation_towards_node2d")

# Calls volley.<method>(player, 0, -1), passing only as many arguments as the method takes.
func _call_all_bullets(volley: Object, method: StringName) -> void:
	if not volley.has_method(method):
		return
	var args := [_player, 0, -1]
	for m in volley.get_method_list():
		if m.name == String(method):
			args.resize(clampi(m.args.size(), 1, 3))
			break
	volley.callv(method, args)
