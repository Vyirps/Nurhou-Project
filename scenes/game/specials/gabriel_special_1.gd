extends SCHealthPhase

# Gabriel's black hole. While this spell card runs, a BlackHole (black_hole.gd):
# - pulls ONLY the player towards it (bullets are not sped up, so the player can still dodge),
# - makes this card's bullets home on it (the spawners' own homing, aimed at the
#   "black_hole" group), so they look pulled in too,
# - swallows this card's bullets that touch it: the bullet is removed, no damage, and the
#   hole gets bigger and pulls harder (see the BlackHole's Size and Pull exports),
# - shrinks away when the card ends.
#
# How bullets reach it:
# - While open, the hole sits on physics layer `hole_layer`. When this card starts, that
#   layer is added to the collision mask of this card's bullet spawners, so only this
#   card's bullets touch the hole (the player's shots fly straight through it).
# - The hit arrives on BulletFactory2D.area_entered: the bullet is removed there.
# - stage_controller._on_bullet_hit skips targets in the "black_hole" group, so the hole is
#   never treated as a damage receiver (otherwise it would look up its parents for
#   take_damage and hurt the boss).
#
# Setup: add a BlackHole node as a child of this phase (give it an AnimatedSprite2D child or
# set its Sprite Frames), place it, and drag it into `black_hole`.

enum HolePlace { FIXED, AT_BOSS, FOLLOW_BOSS }

@export_group("Black Hole")
@export var black_hole: BlackHole
@export var place := HolePlace.FIXED                # FIXED: where you put it in the editor; AT_BOSS: on the boss when the card starts; FOLLOW_BOSS: stays on the boss
@export var boss_offset := Vector2.ZERO             # added to the boss position for AT_BOSS / FOLLOW_BOSS
@export_range(1, 32) var hole_layer := 11           # physics layer number the hole uses while open (Kurei's portals use 10)
@export_range(0.0, 30.0, 0.1, "suffix:s") var open_delay := 0.5   # wait after the card starts before the hole opens

@export_group("Bullet Homing")
@export var bullet_homing := true                                             # this card's spawners home on the black hole
@export_range(0.0, 50.0, 0.1) var homing_smoothing := 4.0                    # 0 snaps, higher turns more gently
@export_range(0.0, 60.0, 0.1, "suffix:s") var homing_duration := 0.0          # stop steering after this long (0 = forever)

var _gen := 0                     # bumped on shutdown, so a pending open stops
var _hole_bit := 0
var _masked_data: Array = []      # spawn data we added the hole bit to
var _saved_homing := {}           # spawner -> its homing settings before this card, restored on shutdown

func activate(actor: Node2D) -> void:
	super(actor)
	if black_hole == null:
		push_warning("%s: no black_hole set, making a plain one (no art)" % name)
		black_hole = BlackHole.new()
		add_child(black_hole)
	_hole_bit = 1 << (hole_layer - 1)
	_add_hole_mask()
	if bullet_homing:
		_set_spawner_homing()
	var factory := GLOBALS.BULLET_FACTORY
	if factory and not factory.area_entered.is_connected(_on_bullet_area_entered):
		factory.area_entered.connect(_on_bullet_area_entered)
	_gen += 1
	_open_after_delay(_gen)

func deactivate() -> void:
	super()
	_shutdown(true)

func _exit_tree() -> void:
	_shutdown(false)

func _open_after_delay(gen: int) -> void:
	if open_delay > 0.0:
		await get_tree().create_timer(open_delay, false).timeout    # pause-aware
	if not _active or gen != _gen or not is_instance_valid(black_hole):
		return
	_place_hole()
	black_hole.open(_hole_bit)

func _shutdown(animated: bool) -> void:
	_gen += 1
	var factory := GLOBALS.BULLET_FACTORY
	if factory and is_instance_valid(factory):
		if factory.area_entered.is_connected(_on_bullet_area_entered):
			factory.area_entered.disconnect(_on_bullet_area_entered)
	_remove_hole_mask()
	_restore_spawner_homing()
	if black_hole and is_instance_valid(black_hole) and black_hole.is_inside_tree():
		if animated and black_hole.is_open:
			black_hole.close()
		elif not animated:
			black_hole.close_now()

func _place_hole() -> void:
	if place != HolePlace.FIXED and is_instance_valid(_actor):
		black_hole.global_position = _actor.global_position + boss_offset

# --- every physics tick: pull the player ---

func _physics_process(delta: float) -> void:
	if not _active or black_hole == null or not black_hole.is_open:
		return
	if place == HolePlace.FOLLOW_BOSS:
		_place_hole()
	if not GLOBALS.FROZEN:
		_pull_player(delta)

func _pull_player(delta: float) -> void:
	var p := controller.player if controller and is_instance_valid(controller.player) else player
	if p == null or not is_instance_valid(p) or p._dead_anim:
		return
	var v := black_hole.pull_velocity(p.global_position)
	if v == Vector2.ZERO:
		return
	var step := v * delta * p.time_scale                  # time slow / stop applies to the pull too
	var room := p.global_position.distance_to(black_hole.global_position) - black_hole.dead_zone
	step = step.limit_length(maxf(room, 0.0))              # never overshoot the center
	p.move_and_collide(step)                               # walls still stop the player

# --- bullets ---

func _on_bullet_area_entered(target: Object, volley: BulletVolley2D, bullet_index: int) -> void:
	if not _active or target == null or target != black_hole or not black_hole.is_open:
		return                             # every other hit (player hurtbox, enemies) is not ours
	volley.disable_bullet(bullet_index)    # swallowed: gone at once, no damage, no bounce
	black_hole.consume(1)

# --- collision masks ---

func _add_hole_mask() -> void:
	_masked_data.clear()
	for s in phase_spawners:
		if s and s.spawner is BulletSpawner2D and s.spawner.spawn_data:
			var data = s.spawner.spawn_data
			if not data in _masked_data:
				data.collision_mask = data.collision_mask | _hole_bit
				_masked_data.append(data)

func _remove_hole_mask() -> void:
	for data in _masked_data:
		if data:
			data.collision_mask = data.collision_mask & ~_hole_bit
	_masked_data.clear()

# --- homing: the spawners' own homing, aimed at the "black_hole" group ---

func _set_spawner_homing() -> void:
	_saved_homing.clear()
	for s in phase_spawners:
		if s == null or s.spawner is not BulletSpawner2D:
			continue
		var sp: BulletSpawner2D = s.spawner
		_saved_homing[sp] = {
			"homing_enabled": sp.homing_enabled,
			"homing_target_source": sp.homing_target_source,
			"homing_node_group": sp.homing_node_group,
			"homing_smoothing": sp.homing_smoothing,
			"homing_duration_sec": sp.homing_duration_sec,
		}
		sp.homing_delay_sec = 0.5
		sp.homing_take_control_of_texture_rotation = true
		sp.homing_enabled = true
		sp.homing_target_source = BulletSpawner2D.HOMING_SOURCE_NODE_GROUP
		sp.homing_node_group = &"black_hole"
		sp.homing_smoothing = homing_smoothing
		sp.homing_duration_sec = homing_duration

func _restore_spawner_homing() -> void:
	for sp in _saved_homing:
		if is_instance_valid(sp):
			for key in _saved_homing[sp]:
				sp.set(key, _saved_homing[sp][key])
	_saved_homing.clear()
