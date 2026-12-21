class_name StageController
extends Node

const RANK_MULTIPLIER := {
	Difficulty.Type.EASY: 0.5,
	Difficulty.Type.NORMAL: 1.0,
	Difficulty.Type.HARD: 1.5,
	Difficulty.Type.LUNATIC: 2.0,
}

signal all_stages_cleared

@export var stages: Array[Stage]
@export var skills: SkillManager
@export var player_parent: Node
@export var points_area : Area2D
@export var hud : HUD
@export var background: BackgroundController
@export var popups: PickupPopups
@export var graze_sparks: GrazeSparks
@export var shake_target: Node

@export_group("Extends")
@export var max_lives := 7                    # extra lives can't go past this
@export var max_bombs := 7                    # bombs can't go past this
@export var extend_every_points := 1000000    # an extra life every this many points, 0 turns it off
@export_group("")

@export var ending_delay := 2.0               # seconds between the last stage clear and the ending scene

@onready var damage_sfx : AudioStream = preload("res://assets/sfx/damage.wav")
@onready var pickup_sfx : AudioStream = preload("res://assets/sfx/pickup.wav")
@onready var graze_sfx: AudioStream = preload("res://assets/sfx/graze.wav")
@onready var extend_sfx: AudioStream = preload("res://assets/sfx/extend.wav")

var selected_character: PlayerData
var difficulty: Difficulty.Type
var player: BasePlayer
var _stage_index := -1
var _current: Stage
var bullet_factory: BulletFactory2D
var _player_targets: BulletTargets2D
var _sparks_this_frame := 0
var _shake_tween: Tween
var _shake_origin := Vector2.ZERO
var _next_extend_score := 0

func start() -> void:
	Difficulty.current = difficulty
	player = selected_character.scene.instantiate() as BasePlayer
	player.stage_controller = self
	hud.set_difficulty(difficulty)
	hud.load_high_score(selected_character.player_name, difficulty)
	_player_targets = BulletTargets2D.new()
	_player_targets = BulletTargets2D.from_node(player)
	player_parent.add_child(player)
	player.died.connect(_on_player_died)
	_next_extend_score = _next_extend_after(Score.instance.total)
	if not Score.instance.changed.is_connected(_on_score_changed):
		Score.instance.changed.connect(_on_score_changed)
	hud.bind_player(player)
	skills.setup(player)
	skills.dialogue = hud.dialogue
	hud.bind_skills(skills)
	for s in stages:
		s.deactivate()
	_start_next_stage()
	points_area.body_entered.connect(_on_points_area_body_entered)
	points_area.body_exited.connect(_on_points_area_body_exited)
	GLOBALS.BULLET_FACTORY.area_entered.connect(_on_bullet_hit)
	GLOBALS.BULLET_FACTORY.body_entered.connect(_on_drop_hit)
	GLOBALS.BULLET_FACTORY.pickup_collected.connect(_on_gem_collected)
	GLOBALS.BULLET_FACTORY.laser_hit.connect(_on_laser_hit)
	GLOBALS.BULLET_FACTORY.volley_spawned.connect(_on_drops_spawned)	
	GLOBALS.BULLET_FACTORY.bullet_grazed.connect(_on_grazed)	
	
	points_area.collision_mask = 1

func _physics_process(_delta: float) -> void:
	_sparks_this_frame = 0

func shake_screen(duration := 0.5, strength := 8.0) -> Tween:
	var prop := "offset" if shake_target is Camera2D else "position"
	if _shake_tween and _shake_tween.is_valid():
		_shake_tween.kill()
		shake_target.set(prop, _shake_origin)                # restore before starting a new shake
	_shake_origin = shake_target.get(prop)

	_shake_tween = create_tween()
	_shake_tween.tween_method(func(t: float) -> void:
		var amp := strength * (1.0 - t)                      # fades out
		shake_target.set(prop, _shake_origin + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * amp),
		0.0, 1.0, duration)
	_shake_tween.tween_callback(func() -> void: shake_target.set(prop, _shake_origin))
	return _shake_tween
		
# ---------- extends (extra life / bomb) ----------

func give_life(at: Vector2) -> bool:
	if player == null or not player.add_life(max_lives):
		return false
	AudioManager.play_sfx(extend_sfx)
	popups.add_popup(at, "1UP")
	return true

func give_bomb(at: Vector2) -> bool:
	if player == null or not player.add_bomb(max_bombs):
		return false
	AudioManager.play_sfx(extend_sfx)
	popups.add_popup(at, "BOMB")
	return true

func _next_extend_after(total: int) -> int:
	if extend_every_points <= 0:
		return 0
	return total - total % extend_every_points + extend_every_points

func _on_score_changed(total: int, _delta: int, _source: Score.Source) -> void:
	if extend_every_points <= 0 or player == null:
		return
	if total < _next_extend_score - extend_every_points:      # score was reset
		_next_extend_score = _next_extend_after(total)
		return
	while total >= _next_extend_score:
		_next_extend_score += extend_every_points
		give_life(player.global_position)

func _on_grazed(target: Node2D, volley: BulletVolley2D, bullet_index: int, zone: GrazeZone2D, ring_index: int) -> void:
	if target is not BasePlayer:
		return
	
	var p : BasePlayer = target
	if p.invulnerable:
		return
			
	player.add_graze()
	Score.add(1, Score.Source.GRAZE)
	AudioManager.play_spam(graze_sfx)

	if _sparks_this_frame >= 6:
		return                                              # a mass graze doesn't need a spark per bullet
	_sparks_this_frame += 1
	var at: Vector2 = volley.get_bullet_transform(bullet_index).origin   # use your getter's real name
	graze_sparks.add_spark(at, at - player.global_position)
	
func _on_drops_spawned(volley: BulletVolley2D, spawner: PatternSpawner2D) -> void:
	if volley.shared_bullets_custom_data is PointData:
		if not volley.is_homing_following() and PointDrops._targets != null:
			PointDrops._apply_homing(volley)

func _on_gem_collected(_target: Node2D, _at: Vector2, _volley: BulletVolley2D, _bullet: int, value: Variant) -> void:
	Score.add(value, Score.Source.BULLET_CLEAR)
	popups.add_popup(_at, str(10))
	AudioManager.play_point(pickup_sfx, -6.0)

func _on_laser_hit(target: Object, laser: LaserVolley2D, _beam: int, _at: Vector2) -> void:
	var data = laser.get_custom_data()                   # stamped at fire time, survives a freed spawner
	if not data is BulletDamage:
		var spawner := laser.get_owner_spawner()
		if spawner == null:
			return                                       # orphaned laser with no stamp, nothing to apply
		if spawner.is_in_group(&"player_gun"):
			data = player.bullet_damage                  # read at hit time, so power-ups apply at once
		else:
			data = spawner.get_meta(&"bullet_damage", null)
	if data is BulletDamage:
		_apply_damage(target, data, {"laser": laser})

func _apply_damage(target: Object, data: BulletDamage, info: Dictionary = {}) -> void:
	var receiver := _find_receiver(target as Node)
	if receiver == null:
		return
	if receiver is BasePlayer:
		receiver.take_damage(data.amount, &"", info)     # async (awaits its hit flash), so don't use its result
		return
	var dealt = receiver.take_damage(data.amount)
	if dealt is int and dealt > 0 and (receiver is Enemy or receiver is Boss):
		Score.add(dealt * 10, Score.Source.DAMAGE)

func _on_drop_hit(target: Object, volley: BulletVolley2D, bullet_index: int) -> void:
	var data = volley.shared_bullets_custom_data
	if data is PointData:
		match data.kind:
			PointData.Kind.POWER: 
				player._change_power(data.value)
				Score.add(10, Score.Source.POINT_DROP)
				popups.add_popup(volley.get_bullet_transform(bullet_index).origin, str(10))
			PointData.Kind.SCORE: 
				Score.add(data.value, Score.Source.POINT_DROP)
				popups.add_popup(volley.get_bullet_transform(bullet_index).origin, str(data.value))
			PointData.Kind.BOMB:
				give_bomb(volley.get_bullet_transform(bullet_index).origin)
			PointData.Kind.LIFE:
				give_life(volley.get_bullet_transform(bullet_index).origin)
		AudioManager.play_point(pickup_sfx, -6.0)
		
func _on_bullet_hit(target: Object, volley: BulletVolley2D, bullet_index: int) -> void:
	if target is Node and (target.is_in_group(&"bullet_portal") or target.is_in_group(&"black_hole")):
		return                                           # portals / black holes handle their own hits (kurei_special.gd, gabriel_special_1.gd)
	var data = volley.shared_bullets_custom_data
	if data is PointData:
		match data.kind:
			PointData.Kind.POWER: 
				player._change_power(data.value)
				Score.add(10, Score.Source.POINT_DROP)
				popups.add_popup(volley.get_bullet_transform(bullet_index).origin, str(10))
			PointData.Kind.SCORE: 
				Score.add(data.value, Score.Source.POINT_DROP)
				popups.add_popup(volley.get_bullet_transform(bullet_index).origin, str(data.value))
			PointData.Kind.BOMB:
				give_bomb(volley.get_bullet_transform(bullet_index).origin)
			PointData.Kind.LIFE:
				give_life(volley.get_bullet_transform(bullet_index).origin)
		AudioManager.play_point(pickup_sfx, -6.0)
		
	elif data is BulletDamage:
		var receiver := _find_receiver(target as Node)
		if receiver is BasePlayer:
			receiver.take_damage(data.amount, &"", {"volley": volley, "bullet_index": bullet_index})
		elif receiver:
			var amount: int = data.amount
			if (receiver is Enemy or receiver is Boss) and player and data != player.bomb_bullet_damage:
				amount = player.modify_hit_damage(amount, receiver, volley.get_bullet_transform(bullet_index).origin)   # crits etc.
			receiver.take_damage(amount, "")
			if receiver is Enemy or receiver is Boss:
				Score.add(amount * 1, Score.Source.DAMAGE)
				AudioManager.play_damage(damage_sfx, -5)

func _find_receiver(node: Node) -> Node:
	while node and not node.has_method("take_damage"):
		node = node.get_parent()
	return node

func _on_points_area_body_entered(body: Node2D) -> void:
	if body == player:
		PointDrops.set_homing(_player_targets)

func _on_points_area_body_exited(body: Node2D) -> void:
	if body == player:
		PointDrops.set_homing(null)
		
func _start_next_stage() -> void:
	if _current:
		_current.deactivate()
		_current = null

	_stage_index += 1
	if _stage_index >= stages.size():
		_on_all_stages_cleared()
		return

	hud.set_stage(_stage_index + 1, is_final_stage())
	_current = stages[_stage_index]
	_current.controller = self
	_current.stage_cleared.connect(_on_stage_cleared, CONNECT_ONE_SHOT)
	background.start_stage(_current.background_texture, _current.scroll_speed)
	_current.activate()
	player.respawn(false)              # keep the bombs from the last stage (a new game starts a fresh player)

# 1-based stage the run is on (or ended on). Clamped so a full clear reports the last stage.
func get_stage_number() -> int:
	return clampi(_stage_index + 1, 1, max(stages.size(), 1))

# True while the run is on the last stage in `stages`.
func is_final_stage() -> bool:
	return _stage_index == stages.size() - 1

# True once every stage has been beaten.
func is_cleared() -> bool:
	return _stage_index >= stages.size()

func _on_stage_cleared() -> void:
	var rank_mpr: float = RANK_MULTIPLIER.get(difficulty, 1.0)
	hud.stageclear.show_results(_stage_index + 1, player, difficulty, rank_mpr)
	await hud.stageclear.finished
	_start_next_stage()
	
func _on_player_died() -> void:
	hud.deathscreen.show_death(selected_character.player_name, difficulty, Score.instance.total,
		get_stage_number(), is_cleared())

func _on_all_stages_cleared() -> void:
	all_stages_cleared.emit()
	_freeze_player()
	hud.pausemenu.lock()                 # no pausing (or quitting) between here and the ending
	var invincible: bool = Settings.invincible
	var results: Dictionary = {}
	if not invincible:
		# save right away, so the clear is on the leaderboard even if the game is closed during the ending
		results = SaveManager.submit_score(selected_character.player_name, difficulty,
			Score.instance.total, get_stage_number(), true)
	await get_tree().create_timer(ending_delay, false).timeout
	var game := _find_game()
	if game == null:
		push_warning("StageController: no Game node above the stage controller, can't show the ending")
		return
	if invincible:
		game.quit_to_menu()                # Options > Invincible: no score, no ending, straight back to the menu
	else:
		game.go_to_ending(results)

# Stops the player from moving, shooting, bombing, using abilities or getting hit.
func _freeze_player() -> void:
	GLOBALS.IS_TRYING_TO_SHOOT = false
	skills.process_mode = Node.PROCESS_MODE_DISABLED       # ability hotkeys
	if player == null or not is_instance_valid(player):
		return
	player.enable_guns(false)
	player.invulnerable = true
	player.velocity = Vector2.ZERO
	player.process_mode = Node.PROCESS_MODE_DISABLED       # movement, bombs, and skills (its children)

func _find_game() -> Game:
	var node := get_parent()
	while node != null and not node is Game:
		node = node.get_parent()
	return node as Game
