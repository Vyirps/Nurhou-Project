extends AbilitySkill
 
## Kill Aura (ability)
## For `duration` seconds every gun of the player (main shot and orbs, never the bomb) fires
## bullets that home to the nearest enemy or boss (group "enemy"). Bullets fired during the aura
## keep homing after it ends. Laser guns turn to face the nearest on-screen enemy or boss
## (the spawner node itself is rotated, so beams that follow their spawner sweep onto the target).
## The player's sprite gets a red outline while it lasts.
## Attribute: duration (s).
 
## 0 snaps straight to the target, higher turns more gently.
@export var homing_smoothing := 6.0
## How long each bullet keeps homing after it's fired (seconds). 0 = forever.
@export var bullet_homing_time := 3.0
## How fast laser guns turn toward their target (degrees per second).
@export var laser_turn_rate := 360.0
## The direction a laser gun fires at its normal rotation, in degrees (-90 = straight up).
@export var laser_rest_angle := -90.0
@export var outline_color := Color(1.0, 0.15, 0.15)
## Outline thickness in texture pixels (the sprite is drawn at 2x, so 1 = 2 screen px).
@export var outline_width := 1.0
 
const OUTLINE_SHADER := """
shader_type canvas_item;
uniform vec4 outline_color : source_color = vec4(1.0, 0.15, 0.15, 1.0);
uniform float width = 1.0;
 
void fragment() {
	vec4 c = COLOR;
	vec2 px = TEXTURE_PIXEL_SIZE * width;
	float a = 0.0;
	a += texture(TEXTURE, UV + vec2(px.x, 0.0)).a;
	a += texture(TEXTURE, UV - vec2(px.x, 0.0)).a;
	a += texture(TEXTURE, UV + vec2(0.0, px.y)).a;
	a += texture(TEXTURE, UV - vec2(0.0, px.y)).a;
	a += texture(TEXTURE, UV + px).a;
	a += texture(TEXTURE, UV - px).a;
	a += texture(TEXTURE, UV + vec2(px.x, -px.y)).a;
	a += texture(TEXTURE, UV + vec2(-px.x, px.y)).a;
	vec4 o = outline_color;
	o.a *= min(a, 1.0) * (1.0 - c.a);
	COLOR = mix(o, c, c.a);
}
"""
 
const KEYS := [&"homing_enabled", &"homing_target_source", &"homing_node_group",
	&"homing_smoothing", &"homing_duration_sec", &"homing_target_selection"]
 
var _run := 0
var _active := false
var _saved := {}                 # bullet spawner -> {property: old value}
var _lasers := {}                # laser spawner -> its rotation before the aura
var _old_material: Material
var _outline: ShaderMaterial
 
func activate() -> void:
	_run += 1
	var run := _run
	_start()
	await get_tree().create_timer(get_value(&"duration"), false).timeout   # false: pauses with the game
	if run != _run or not is_inside_tree():
		return
	_stop()
 
func _start() -> void:
	if _active:
		return
	_active = true
	for gun in player.guns:
		if gun.spawner is LaserSpawner2D:
			if not _lasers.has(gun.spawner):              # orbs can list the same spawner twice
				_lasers[gun.spawner] = gun.spawner.rotation
			continue
		var s := gun.spawner as BulletSpawner2D
		if s == null or _saved.has(s):
			continue
		var old := {}
		for k in KEYS:
			old[k] = s.get(k)
		_saved[s] = old
		s.set(&"homing_enabled", true)
		s.set(&"homing_target_source", BulletSpawner2D.HOMING_SOURCE_NODE_GROUP)
		s.set(&"homing_node_group", &"enemy")
		s.set(&"homing_smoothing", homing_smoothing)
		s.set(&"homing_duration_sec", bullet_homing_time)        # then they fly straight on
		if ClassDB.class_has_integer_constant(&"BulletSpawner2D", &"HOMING_SELECT_NEAREST"):
			s.set(&"homing_target_selection", ClassDB.class_get_integer_constant(&"BulletSpawner2D", &"HOMING_SELECT_NEAREST"))
	_show_outline()
 
func _physics_process(delta: float) -> void:
	if not _active or _lasers.is_empty():
		return
	var step := deg_to_rad(laser_turn_rate) * delta
	for key in _lasers:
		if not is_instance_valid(key):
			continue
		var s: Node2D = key
		var target := _nearest_enemy(s.global_position)
		if target == null:
			continue
		var rest: float = s.get_parent().global_rotation + _lasers[s]      # the gun's normal global rotation
		var want := rest + angle_difference(deg_to_rad(laser_rest_angle), (target.global_position - s.global_position).angle())
		s.global_rotation = rotate_toward(s.global_rotation, want, step)
 
func _nearest_enemy(from: Vector2) -> Node2D:
	var best: Node2D = null
	var best_d := INF
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node2D
		if n == null or (n is Area2D and not (n as Area2D).monitorable):
			continue                                  # off-screen / not hittable yet
		var d := from.distance_squared_to(n.global_position)
		if d < best_d:
			best_d = d
			best = n
	return best
 
func _stop() -> void:
	if not _active:
		return
	_active = false
	for s in _saved:
		if is_instance_valid(s):
			for k in _saved[s]:
				s.set(k, _saved[s][k])
	_saved.clear()
	for s in _lasers:
		if is_instance_valid(s):
			s.rotation = _lasers[s]
	_lasers.clear()
	_hide_outline()
 
func _show_outline() -> void:
	if _outline == null:
		var sh := Shader.new()
		sh.code = OUTLINE_SHADER
		_outline = ShaderMaterial.new()
		_outline.shader = sh
	_outline.set_shader_parameter(&"outline_color", outline_color)
	_outline.set_shader_parameter(&"width", outline_width)
	_old_material = player.sprite.material
	player.sprite.material = _outline
 
func _hide_outline() -> void:
	if player and is_instance_valid(player.sprite) and player.sprite.material == _outline:
		player.sprite.material = _old_material
 
func _exit_tree() -> void:
	_stop()
 
