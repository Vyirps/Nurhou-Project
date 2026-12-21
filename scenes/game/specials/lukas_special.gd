extends SCHealthPhase

# Nearsightedness: while this spell card is active, everything in the play area
# except a small circle around the player is covered in white. Fades in on
# activate() and out on deactivate(). The HUD (boss bar, side bar) is outside the
# play area's SubViewport, so it stays visible.

@export_group("Nearsightedness")
@export_range(8.0, 1000.0, 1.0, "suffix:px") var sight_radius := 110.0       # clear circle around the player
@export_range(0.0, 200.0, 1.0, "suffix:px") var sight_edge_softness := 30.0  # blur of the circle's edge (inside the radius)
@export_range(0.0, 10.0, 0.05, "suffix:s") var sight_delay := 1.0            # wait after activate before the fade in starts
@export_range(0.0, 10.0, 0.05, "suffix:s") var sight_fade_time := 1.0        # fade in on activate, fade out on deactivate
@export var sight_color := Color.WHITE
@export var sight_layer := 10                                                # CanvasLayer order inside the play area

const _SHADER_CODE := """
shader_type canvas_item;

uniform vec2 rect_size;
uniform vec2 center;
uniform float radius = 110.0;
uniform float softness = 30.0;
uniform vec4 fog_color : source_color = vec4(1.0);
uniform float strength = 0.0;

void fragment() {
	float d = distance(UV * rect_size, center);
	float fog = smoothstep(radius - softness, radius, d);
	COLOR = vec4(fog_color.rgb, fog_color.a * fog * strength);
}
"""

static var _shader: Shader

var _fog_layer: CanvasLayer
var _fog_rect: ColorRect
var _fog_material: ShaderMaterial
var _fog_tween: Tween

func _ready() -> void:
	set_process(false)

func activate(actor: Node2D) -> void:
	super(actor)
	_show_fog()

func deactivate() -> void:
	super()
	_hide_fog()

func _show_fog() -> void:
	if _fog_layer == null or not is_instance_valid(_fog_layer):
		if _shader == null:
			_shader = Shader.new()
			_shader.code = _SHADER_CODE
		_fog_material = ShaderMaterial.new()
		_fog_material.shader = _shader
		_fog_material.set_shader_parameter(&"strength", 0.0)

		_fog_layer = CanvasLayer.new()
		_fog_layer.name = "NearsightFog"
		_fog_layer.layer = sight_layer
		_fog_rect = ColorRect.new()
		_fog_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fog_rect.material = _fog_material
		_fog_layer.add_child(_fog_rect)
		add_child(_fog_layer)    # this phase lives inside the play area SubViewport, so the layer only covers the play area

	_fog_material.set_shader_parameter(&"radius", sight_radius)
	_fog_material.set_shader_parameter(&"softness", minf(sight_edge_softness, sight_radius))
	_fog_material.set_shader_parameter(&"fog_color", sight_color)
	_update_fog()
	set_process(true)
	_fade_fog_to(1.0, sight_delay)

func _hide_fog() -> void:
	if _fog_layer == null or not is_instance_valid(_fog_layer):
		return
	_fade_fog_to(0.0).tween_callback(_free_fog)

func _fade_fog_to(target: float, delay := 0.0) -> Tween:
	if _fog_tween and _fog_tween.is_valid():
		_fog_tween.kill()
	_fog_tween = _fog_layer.create_tween()
	if delay > 0.0:
		_fog_tween.tween_interval(delay)
	var from: float = _fog_material.get_shader_parameter(&"strength")
	_fog_tween.tween_method(func(v: float) -> void:
		_fog_material.set_shader_parameter(&"strength", v),
		from, target, sight_fade_time * absf(target - from))
	return _fog_tween

func _free_fog() -> void:
	set_process(false)
	if is_instance_valid(_fog_layer):
		_fog_layer.queue_free()
	_fog_layer = null
	_fog_rect = null
	_fog_material = null

func _process(_delta: float) -> void:
	_update_fog()

func _update_fog() -> void:
	if _fog_rect == null:
		return
	var view_size := get_viewport().get_visible_rect().size
	_fog_rect.position = Vector2.ZERO
	_fog_rect.size = view_size
	_fog_material.set_shader_parameter(&"rect_size", view_size)

	if controller and is_instance_valid(controller.player):
		player = controller.player
	if player and is_instance_valid(player):
		# Player position in the play area's screen space (follows camera / screen shake).
		_fog_material.set_shader_parameter(&"center", player.get_global_transform_with_canvas().origin)
