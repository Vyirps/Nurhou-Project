extends SCHealthPhase

# Bullet portals: one-way portals that teleport this spell card's bullets.
# from_portals[i] sends bullets to to_portals[i]. Only From portals can be hit, so a
# bullet that comes out of a To portal can't go back (from -> to, never to -> from).
#
# Each pair opens after a random delay (spawn_delay_min..max), stays open for a random
# time (stay_time_min..max), closes, and starts over. Every pair rolls its own times.
#
# How a hit becomes a teleport:
# - While open, a From portal sits on physics layer `portal_layer`. When this card starts,
#   that layer is added to the collision mask of this card's bullet spawners, so only
#   this card's bullets can enter a portal (the player's shots and other cards' bullets
#   fly straight through).
# - The bullet reports the hit on BulletFactory2D.area_entered. Here the bullet is
#   teleported and its collision count reset to 0, so the portal hit does not use up
#   one of its hits and it survives (Bullet Max Collision Count stays as you set it).
# - stage_controller._on_bullet_hit skips targets in the "bullet_portal" group, so the
#   portal is never treated as a damage receiver (otherwise it would look up its parents
#   for take_damage and hurt the boss).

enum ExitDirection { KEEP, PORTAL_ROTATION, AT_PLAYER }

@export_group("Portals")
@export var from_portals: Array[BulletPortal]          # entrance i ...
@export var to_portals: Array[BulletPortal]            # ... comes out at exit i
@export_range(1, 32) var portal_layer := 10            # physics layer number the From portals use while open

@export_group("Portal Timing")
@export_range(0.0, 60.0, 0.1, "suffix:s") var spawn_delay_min := 1.0    # wait before a pair opens
@export_range(0.0, 60.0, 0.1, "suffix:s") var spawn_delay_max := 3.0
@export_range(0.0, 60.0, 0.1, "suffix:s") var stay_time_min := 3.0      # how long a pair stays fully open
@export_range(0.0, 60.0, 0.1, "suffix:s") var stay_time_max := 6.0
@export var repeat := true                                              # off: each pair opens only once

@export_group("Teleport")
@export var keep_offset := true            # come out at the matching spot of the exit (off: at its center)
@export var exit_direction := ExitDirection.KEEP
@export_range(0.0, 30.0, 0.1, "suffix:s") var extra_life_time := 0.0    # added to the bullet's remaining lifetime on teleport

var _gen := 0                              # bumped on deactivate, so old open/close loops stop
var _portal_bit := 0
var _masked_data: Array = []               # spawn data we added the portal bit to

func activate(actor: Node2D) -> void:
	super(actor)
	_portal_bit = 1 << (portal_layer - 1)
	_add_portal_mask()
	var factory := GLOBALS.BULLET_FACTORY
	if factory and not factory.area_entered.is_connected(_on_bullet_area_entered):
		factory.area_entered.connect(_on_bullet_area_entered)
	if from_portals.size() != to_portals.size():
		push_warning("%s: from_portals (%d) and to_portals (%d) differ in size, extra portals are ignored"
			% [name, from_portals.size(), to_portals.size()])
	_gen += 1
	for i in mini(from_portals.size(), to_portals.size()):
		if from_portals[i] and to_portals[i]:
			_run_pair(i, _gen)

func deactivate() -> void:
	super()
	_shutdown()

func _exit_tree() -> void:
	_shutdown()

func _shutdown() -> void:
	_gen += 1
	var factory := GLOBALS.BULLET_FACTORY
	if factory and is_instance_valid(factory) and factory.area_entered.is_connected(_on_bullet_area_entered):
		factory.area_entered.disconnect(_on_bullet_area_entered)
	_remove_portal_mask()
	for p in from_portals + to_portals:
		if p and is_instance_valid(p):
			p.close_now()

# --- open / close loop, one per pair ---

func _run_pair(i: int, gen: int) -> void:
	var from := from_portals[i]
	var to := to_portals[i]
	while _active and gen == _gen:
		await _wait(randf_range(spawn_delay_min, maxf(spawn_delay_min, spawn_delay_max)))
		if not _active or gen != _gen:
			return
		from.open(_portal_bit)
		to.open(0)                                 # exits are never hit, so no layer
		await _wait(maxf(from.grow_time, to.grow_time) + randf_range(stay_time_min, maxf(stay_time_min, stay_time_max)))
		if not _active or gen != _gen:
			return
		from.close()
		to.close()
		await _wait(maxf(from.shrink_time, to.shrink_time))
		if not repeat:
			return

func _wait(seconds: float) -> void:
	# Pause-aware (process_always = false), so the pause menu holds the portals too.
	await get_tree().create_timer(maxf(seconds, 0.0), false).timeout

# --- teleport ---

func _on_bullet_area_entered(target: Object, volley: BulletVolley2D, bullet_index: int) -> void:
	if not _active or target is not BulletPortal:
		return                                                  # every other hit (player hurtbox, enemies) is not ours
	var i := from_portals.find(target)
	if i == -1 or i >= to_portals.size():
		return
	var from := from_portals[i]
	var to := to_portals[i]
	if not from.is_open or to == null:
		return

	volley.set_bullet_collision_count(bullet_index, 0)          # the portal hit doesn't count, the bullet lives on

	var pos: Vector2 = volley.get_bullet_transform(bullet_index).origin
	var exit_pos := to.global_position
	if keep_offset:
		exit_pos = to.global_transform * (from.global_transform.affine_inverse() * pos)
	volley.teleport_bullet(bullet_index, exit_pos)

	if exit_direction != ExitDirection.KEEP:
		var speed := volley.get_bullet_velocity(bullet_index).length()
		var dir := Vector2.from_angle(to.global_rotation)
		if exit_direction == ExitDirection.AT_PLAYER:
			var p := controller.player if controller and is_instance_valid(controller.player) else player
			if p and is_instance_valid(p):
				dir = (p.global_position - exit_pos).normalized()
		volley.bullet_set_velocity(bullet_index, dir * speed)

	if extra_life_time > 0.0:
		var left := volley.get_bullet_life_time_left(bullet_index)
		if left > 0.0:                                          # 0 = infinite lifetime, leave it
			volley.set_bullet_life_time_left(bullet_index, left + extra_life_time)

# --- collision masks ---

func _add_portal_mask() -> void:
	_masked_data.clear()
	for s in phase_spawners:
		if s and s.spawner is BulletSpawner2D and s.spawner.spawn_data:
			var data = s.spawner.spawn_data
			if not data in _masked_data:
				data.collision_mask = data.collision_mask | _portal_bit
				_masked_data.append(data)

func _remove_portal_mask() -> void:
	for data in _masked_data:
		if data:
			data.collision_mask = data.collision_mask & ~_portal_bit
	_masked_data.clear()
