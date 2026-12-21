extends SCHealthPhase

func activate(actor: Node2D) -> void:
	super(actor)
	for s in phase_spawners:
		if s == null or s.spawner is not BulletSpawner2D:
			continue
		var sp: BulletSpawner2D = s.spawner
		sp.spawn_data.set_collision_mask_from_array([GLOBALS.PLAYER_LAYER, 9])
		print(sp.spawn_data.collision_mask)
