extends Node

# set these to your real file paths and extensions
const POWER_TEXTURE: Texture2D = preload("res://assets/general/power_drop.png")
const POINT_TEXTURE: Texture2D = preload("res://assets/general/point_drop.png")
const BOMB_TEXTURE: Texture2D = preload("res://assets/general/bomb_drop.png")
const LIFE_TEXTURE_PATH := "res://assets/general/life_drop.png"       # add this image for the life drop...
const LIFE_FALLBACK_PATH := "res://assets/general/life_drop.png"     # ...until then the lives star is used
const EXTRA_SIZE := Vector2(24, 24)                                   # bomb/life drops, a bit bigger than points
const FALL_SPEED := 100.0
const HOMING_SPEED := 700.0
const SPREAD := 24.0          # random offset around the death position

@export var near_homing_radius := 128.0

var power_data: BulletVolleyData2D
var score_data: BulletVolleyData2D
var bomb_data: BulletVolleyData2D
var life_data: BulletVolleyData2D
var _targets: BulletTargets2D = null

var _power_queue: Array[Transform2D] = []
var _score_queue: Array[Transform2D] = []
var _bomb_queue: Array[Transform2D] = []
var _life_queue: Array[Transform2D] = []
var _homing_target: Node2D = null
var GEM := BulletPickupData2D.new()

func _ready() -> void:
	GEM.texture = preload("res://assets/general/gem.png")
	GEM.texture_size = Vector2(22, 22)
	GEM.value = 100
	GEM.scatter_speed_min = 80.0 # the burst out before the magnet takes over
	GEM.scatter_speed_max = 220.0
	GEM.magnet_delay_sec = 0.0
	GEM.magnet_acceleration = 2200.0
	GEM.magnet_max_speed = 1200.0
	GEM.collect_radius = 28.0
	GEM.collision_layer = GLOBALS.PICKUP_LAYER
	GEM.collision_mask = GLOBALS.PICKUP_LAYER
	power_data = _build_data(POWER_TEXTURE, PointData.Kind.POWER)
	score_data = _build_data(POINT_TEXTURE, PointData.Kind.SCORE)
	bomb_data = _build_data(BOMB_TEXTURE, PointData.Kind.BOMB, EXTRA_SIZE)
	life_data = _build_data(_life_texture(), PointData.Kind.LIFE, EXTRA_SIZE)

func _life_texture() -> Texture2D:
	if ResourceLoader.exists(LIFE_TEXTURE_PATH):
		return load(LIFE_TEXTURE_PATH)
	return load(LIFE_FALLBACK_PATH)

func _build_data(tex: Texture2D, kind: PointData.Kind, size := Vector2(16, 16)) -> BulletVolleyData2D:
	var frames := SpriteFrames.new()               # a new SpriteFrames has a "default" animation
	frames.add_frame(&"default", tex)

	var speed := BulletSpeedData2D.new()
	speed.speed = FALL_SPEED                       # VERIFY property name

	var rotation := BulletRotationData2D.new()
	rotation.rotation_speed = 0
	rotation.max_rotation_speed = 0
	
	var info := PointData.new()
	info.kind = kind
	info.value = 100 if kind == PointData.Kind.SCORE else 1     # power: 1 power, bomb/life: 1 each
	

	var d := BulletVolleyData2D.new()
	d.shared_bullet_rotation_data = rotation
	d.sprite_frames = frames                       # VERIFY property name
	d.shared_bullet_speed_data = speed                           # VERIFY property name
	d.shared_bullets_custom_data = info
	d.max_life_time = 100.0
	d.collision_mask = GLOBALS.PICKUP_LAYER
	d.texture_size = size
	return d

# ---------- queueing ----------

func queue_drop(origin: Vector2, power_range: Vector2i, score_range: Vector2i) -> void:
	var power_count := randi_range(power_range.x, power_range.y)
	var score_count := randi_range(score_range.x, score_range.y)
	for i in power_count:
		_power_queue.append(_fall_transform(origin))
	for i in score_count:
		_score_queue.append(_fall_transform(origin))

# Bomb / extra life items (dropped by bosses when the Stage says so, see stage.gd "Boss Drops").
func queue_extra_drop(origin: Vector2, bombs: int, lives: int) -> void:
	for i in bombs:
		_bomb_queue.append(_fall_transform(origin))
	for i in lives:
		_life_queue.append(_fall_transform(origin))

func _clamp_count(n: int, lo: int, hi: int) -> int:
	return 0 if n <= 0 else clampi(n, lo, hi)    # a drop of 0 stays 0, the minimum only applies to real drops

func _fall_transform(origin: Vector2) -> Transform2D:
	var pos := origin + Vector2(randf_range(-SPREAD, SPREAD), randf_range(-SPREAD, 0.0))
	return Transform2D(PI / 2.0, pos)              # bullets face right, so PI/2 points straight down

# ---------- flushing ----------

func _physics_process(_delta: float) -> void:
	_update_homing()
	if _power_queue.is_empty() and _score_queue.is_empty() and _bomb_queue.is_empty() and _life_queue.is_empty():
		return

	var factory: BulletFactory2D = GLOBALS.BULLET_FACTORY
	if not is_instance_valid(factory):
		_power_queue = []
		_score_queue = []
		_bomb_queue = []
		_life_queue = []
		return

	_flush(factory, power_data, _power_queue)
	_power_queue = []
	_flush(factory, score_data, _score_queue)
	_score_queue = []
	_flush(factory, bomb_data, _bomb_queue)
	_bomb_queue = []
	_flush(factory, life_data, _life_queue)
	_life_queue = []

func _flush(factory: BulletFactory2D, data: BulletVolleyData2D, queue: Array[Transform2D]) -> void:
	if queue.is_empty():
		return
	data.transforms = queue
	factory.spawn_volley(data)

# ---------- homing ----------
# Points are steered here every physics tick instead of with homing_follow:
# a point within near_homing_radius of the player (or any point while the player
# is at the top) flies at the player, every other point falls straight down.

func set_homing(targets: BulletTargets2D) -> void:
	_targets = targets                             # non-null = player is at the top, no distance limit

func _apply_homing(volley: BulletVolley2D) -> void:
	# still called by StageController for new drops; steering now happens in _update_homing,
	# so just make sure the volley isn't also following the player through the addon's homing
	if volley.is_homing_following():
		volley.homing_follow(BulletTargets2D.new())
		volley.all_bullets_clear_homing_targets()

func _update_homing() -> void:
	var factory: BulletFactory2D = GLOBALS.BULLET_FACTORY
	if not is_instance_valid(factory):
		return
	if not is_instance_valid(_homing_target):
		_homing_target = get_tree().get_first_node_in_group(&"player") as Node2D
	var has_player := is_instance_valid(_homing_target)
	var player_pos := _homing_target.global_position if has_player else Vector2.ZERO
	var at_top := _targets != null
	var radius_sq := near_homing_radius * near_homing_radius
	var fall_velocity := Vector2.DOWN * FALL_SPEED

	for volley: BulletVolley2D in factory.get_active_volleys():
		if not volley.shared_bullets_custom_data is PointData:
			continue
		for i in volley.get_active_bullet_indexes():
			var pos := volley.get_bullet_transform(i).origin
			var to_player := player_pos - pos
			if has_player and (at_top or to_player.length_squared() <= radius_sq):
				volley.bullet_set_velocity(i, to_player.normalized() * HOMING_SPEED)
			else:
				volley.bullet_set_velocity(i, fall_velocity)

func convert_bullets(player : BasePlayer) -> void:
	GLOBALS.BULLET_FACTORY.convert_all_bullets_to_pickups(GEM, player, GLOBALS.PLAYER_LAYER) 
	end_enemy_lasers()

func clear_all_bullets() -> void:
	for volley in GLOBALS.BULLET_FACTORY.get_active_volleys():
		if volley.shared_bullets_custom_data is BulletDamage:
			volley.clear_all_bullets()
	end_enemy_lasers()

# Ends only enemy lasers: the ones whose collision mask can hit the player. Player lasers
# (charging or firing) are left alone. A laser still charging only shows its warning
# line, so it is ended at once instead of fading.
func end_enemy_lasers() -> void:
	for laser in GLOBALS.BULLET_FACTORY.get_active_lasers():
		if not laser is LaserVolley2D:
			continue
		var data: LaserData2D = laser.get_laser_data()
		if data == null or (data.collision_mask & GLOBALS.PLAYER_LAYER) == 0:
			continue
		laser.end_laser(laser.get_phase() != LaserVolley2D.PHASE_CHARGING)
