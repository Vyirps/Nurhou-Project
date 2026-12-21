extends AbilitySkill

## Weapons For All (ability)
## Turns on `spawner` at the player for `duration` seconds, and slows the player by
## movement_reduction % while it fires. Its bullets hit enemies only and deal the player's
## current shot damage (unless `damage` is set).
## Attributes: duration (s), movement_reduction (%).

## The spawner to fire. Add a BulletSpawner2D (or LaserSpawner2D) as a child of this scene,
## set it up however you like, and assign it here.
@export var spawner: PatternSpawner2D
## On: the spawner moves with the player. Off: it stays where the player was when activated.
@export var follow_player := true
## Damage per bullet. 0 = the player's current shot damage.
@export var damage := 0

var _run := 0
var _dmg: BulletDamage

func _on_learned() -> void:
	if spawner == null:
		push_warning("Weapons For All: no spawner assigned in weapons_for_all.tscn")
		return
	_set_firing(false)
	if spawner is BulletSpawner2D:
		var b := spawner as BulletSpawner2D
		b.spawn_data = b.spawn_data.duplicate() as BulletVolleyData2D   # don't edit the scene's resource
		b.spawn_data.collision_layer = 0
		b.spawn_data.collision_mask = GLOBALS.ENEMY_LAYER
	elif spawner is LaserSpawner2D:
		var l := spawner as LaserSpawner2D
		l.laser_data.collision_mask = GLOBALS.ENEMY_LAYER
		l.laser_fired.connect(func(laser: LaserVolley2D, _i: int) -> void: laser.set_custom_data(_damage_data()))

func activate() -> void:
	if spawner == null:
		return
	_run += 1
	var run := _run
	if spawner is BulletSpawner2D:
		(spawner as BulletSpawner2D).spawn_data.shared_bullets_custom_data = _damage_data()
	spawner.top_level = not follow_player
	if follow_player:
		spawner.position = Vector2.ZERO
	else:
		spawner.global_position = player.global_position
	_set_firing(true)
	player.set_speed_modifier(self, 1.0 - get_value(&"movement_reduction") / 100.0)
	await get_tree().create_timer(get_value(&"duration"), false).timeout   # false: pauses with the game
	if run != _run or not is_inside_tree():
		return
	_set_firing(false)
	player.clear_speed_modifier(self)

func _damage_data() -> BulletDamage:
	if damage <= 0:
		return player.bullet_damage                  # read at fire time, so power-ups count
	if _dmg == null:
		_dmg = BulletDamage.new()
	_dmg.amount = damage
	return _dmg

func _set_firing(on: bool) -> void:
	spawner.set_shooting_enabled(on)
	spawner.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED

func _exit_tree() -> void:
	if player:
		player.clear_speed_modifier(self)
