extends SCHealthPhase

# Time slow: while the boss is moving (moving_action), bullets (enemy and player shots,
# and how fast spawners fire) and the player slow down, and the play area turns
# monochrome. The boss itself, its movement and the spell card timer are not slowed,
# so slow_scale 0 works as a time stop. When the boss stops (staying_action), everything
# goes back to normal speed and the colors fade back in.
#
# With freeze_enemy_spawners off, the enemy spawners keep firing at normal rate and only
# the bullets they fired slow down / stop (new bullets pile up where they spawn until time
# resumes). The player is still slowed the same way: its movement and its guns (fire rate
# and its shots), so at slow_scale 0 only the enemy can shoot.
#
# This does not touch Engine.time_scale, so the pause menu and death screen are not
# affected. Speeds are also reset when this spell card ends or the scene is freed.

@export_group("Time Slow")
@export_range(0.0, 1.0, 0.05) var slow_scale := 0.4                        # bullet speed while slowed (1 = normal, 0 = time stop)
@export_range(0.0, 1.0, 0.05) var player_slow_scale := 0.4                 # player speed while slowed (1 = normal, 0 = frozen)
## On: every bullet and every spawner's fire rate slow down (the bullet factory's time_scale).
## Off: enemy spawners keep firing normally; only the bullets they fired slow down / stop.
@export var freeze_enemy_spawners := true
## Seconds the slow lasts once it starts. 0 = until the boss stops moving (staying_action).
@export_range(0.0, 30.0, 0.05, "suffix:s") var slow_duration := 0.0
@export_range(0.0, 2.0, 0.05, "suffix:s") var slow_ramp_time := 0.25       # seconds to ease in/out
@export_range(0.0, 1.0, 0.05) var mono_strength := 1.0                     # 1 = fully gray
@export var mono_z_index := 2000                                           # gray overlay draws at this z; enemies are lifted above it
@export var time_stop_standing := false

const _SHADER_CODE := """
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float amount = 0.0;

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(mix(c, vec3(g), amount), 1.0);
}
"""

static var _shader: Shader

var _scale := 1.0            # 0..1 blend: 1 = normal speed, 0 = fully slowed
var _mono := 0.0
var _slow_tween: Tween
var _mono_rect: ColorRect
var _mono_material: ShaderMaterial
var _lifted := {}            # enemy -> [z_index, z_as_relative] before we lifted it
var _spawner_base := {}      # enemy spawner -> its volley_time_scale before we slowed it
var _gun_base := {}          # player gun spawner -> its time_scale before we slowed it
var _slow_id := 0            # bumps on every start, so an old slow_duration timer can't end a newer slow

func _ready() -> void:
	set_process(false)

func moving_action() -> void:
	super()
	if not time_stop_standing:
		_start_slow()
	else:
		_stop_slow()

func staying_action() -> void:
	super()
	if time_stop_standing:
		_start_slow()
	else:
		_stop_slow()

func deactivate() -> void:
	super()
	_stop_slow()

func _exit_tree() -> void:
	_kill_tween()
	_set_scale(1.0)              # never leave bullets / player slowed (Play Again, scene change)
	_restore_enemies()
	_restore_spawners()

# --- slow / resume ---

func _start_slow() -> void:
	_ensure_overlay()
	_lift_enemies()
	if not freeze_enemy_spawners:
		_collect_spawners()
	set_process(true)
	_ramp_to(0.0, mono_strength)
	_slow_id += 1
	if slow_duration > 0.0:
		var id := _slow_id
		get_tree().create_timer(slow_duration + slow_ramp_time, false).timeout.connect(func() -> void:
			if id == _slow_id and is_instance_valid(self):
				_stop_slow())

func _stop_slow() -> void:
	if _mono_rect == null and is_equal_approx(_scale, 1.0):
		return
	_ramp_to(1.0, 0.0).tween_callback(_finish_resume)

func _finish_resume() -> void:
	_restore_enemies()
	_restore_spawners()
	_free_overlay()
	set_process(false)

func _ramp_to(target_scale: float, target_mono: float) -> Tween:
	_kill_tween()
	_slow_tween = create_tween()
	_slow_tween.set_parallel(true)
	var t := maxf(slow_ramp_time, 0.001)
	_slow_tween.tween_method(_set_scale, _scale, target_scale, t)
	_slow_tween.tween_method(_set_mono, _mono, target_mono, t)
	_slow_tween.chain()
	return _slow_tween

func _kill_tween() -> void:
	if _slow_tween and _slow_tween.is_valid():
		_slow_tween.kill()
	_slow_tween = null

func _set_scale(v: float) -> void:
	_scale = v
	_apply_scale()

func _apply_scale() -> void:
	var factory := GLOBALS.BULLET_FACTORY
	var bullet_scale := lerpf(slow_scale, 1.0, _scale)
	if freeze_enemy_spawners:
		if factory and is_instance_valid(factory):
			factory.time_scale = bullet_scale
	else:
		for sp in _spawner_base:
			if is_instance_valid(sp):
				sp.volley_time_scale = _spawner_base[sp] * bullet_scale
		for g in _gun_base:
			if is_instance_valid(g):
				g.time_scale = _gun_base[g] * bullet_scale
	var p := controller.player if controller and is_instance_valid(controller.player) else player
	if p and is_instance_valid(p):
		p.time_scale = lerpf(player_slow_scale, 1.0, _scale)

func _set_mono(v: float) -> void:
	_mono = v
	if _mono_material:
		_mono_material.set_shader_parameter(&"amount", v)

# --- monochrome overlay ---

func _ensure_overlay() -> void:
	if _mono_rect and is_instance_valid(_mono_rect):
		return
	if _shader == null:
		_shader = Shader.new()
		_shader.code = _SHADER_CODE
	_mono_material = ShaderMaterial.new()
	_mono_material.shader = _shader
	_mono_material.set_shader_parameter(&"amount", _mono)
	_mono_rect = ColorRect.new()
	_mono_rect.name = "TimeSlowMono"
	_mono_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mono_rect.top_level = true
	_mono_rect.z_as_relative = false
	_mono_rect.z_index = mono_z_index           # everything drawn below this z goes gray
	_mono_rect.material = _mono_material
	add_child(_mono_rect)                        # this phase lives inside the play area SubViewport
	_update_overlay()

func _free_overlay() -> void:
	if _mono_rect and is_instance_valid(_mono_rect):
		_mono_rect.queue_free()
	_mono_rect = null
	_mono_material = null

func _process(_delta: float) -> void:
	_update_overlay()

func _update_overlay() -> void:
	if _mono_rect == null:
		return
	# Cover the visible play area in world space (follows the camera / screen shake).
	var inv := get_viewport().get_canvas_transform().affine_inverse()
	var rect := get_viewport().get_visible_rect()
	var margin := Vector2(64, 64)
	_mono_rect.position = inv * (rect.position - margin)
	_mono_rect.size = (rect.size + margin * 2.0) * inv.get_scale()

# --- keep enemies in color ---
# Anything drawn above the gray overlay's z keeps its color, so enemies are lifted over it
# while slowed and put back afterwards.

func _lift_enemies() -> void:
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e is CanvasItem and not _lifted.has(e):
			_lifted[e] = [e.z_index, e.z_as_relative]
			e.z_as_relative = false
			e.z_index = mono_z_index + 1

func _restore_enemies() -> void:
	for e in _lifted:
		if is_instance_valid(e):
			e.z_index = _lifted[e][0]
			e.z_as_relative = _lifted[e][1]
	_lifted.clear()

# --- enemy spawners (freeze_enemy_spawners off) ---
# Enemy spawners: volley_time_scale slows only the bullets a spawner already fired
# (0 freezes them); the spawner itself keeps firing at its normal rate.
# Player guns: time_scale slows the gun's fire rate and its shots.

func _collect_spawners() -> void:
	for sp in get_tree().get_nodes_in_group(&"enemy_spawner"):
		if not _spawner_base.has(sp) and "volley_time_scale" in sp:
			_spawner_base[sp] = sp.volley_time_scale
	# Player guns are slowed whole (fire rate and their shots), like with the factory.
	var p := controller.player if controller and is_instance_valid(controller.player) else player
	if p and is_instance_valid(p):
		for gun in p.guns:
			var g = gun.spawner
			if g and is_instance_valid(g) and not _gun_base.has(g) and "time_scale" in g:
				_gun_base[g] = g.time_scale

func _restore_spawners() -> void:
	for sp in _spawner_base:
		if is_instance_valid(sp):
			sp.volley_time_scale = _spawner_base[sp]
	_spawner_base.clear()
	for g in _gun_base:
		if is_instance_valid(g):
			g.time_scale = _gun_base[g]
	_gun_base.clear()
