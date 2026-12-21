class_name GrazeSparks
extends Node2D

const LIFETIME := 0.3
const SPEED := 90.0
const MAX_SPARKS := 96
const RADIUS := 2.5
const COLOR := Color(0.75, 0.95, 1.0)

var _items: Array[Dictionary] = []

func _ready() -> void:
	z_index = 60
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat
	set_process(false)

func add_spark(pos: Vector2, away: Vector2) -> void:
	if _items.size() >= MAX_SPARKS:
		_items.remove_at(0)
	var dir := away.normalized().rotated(randf_range(-0.6, 0.6)) if away != Vector2.ZERO else Vector2.from_angle(randf() * TAU)
	_items.append({"pos": pos, "vel": dir * SPEED * randf_range(0.7, 1.2), "age": 0.0})
	set_process(true)

func _process(delta: float) -> void:
	for i in range(_items.size() - 1, -1, -1):
		var it := _items[i]
		it.age += delta
		it.pos += it.vel * delta
		if it.age >= LIFETIME:
			_items.remove_at(i)
	if _items.is_empty():
		set_process(false)
	queue_redraw()

func _draw() -> void:
	for it in _items:
		var t: float = it.age / LIFETIME
		var c := COLOR
		c.a = 1.0 - t
		draw_circle(it.pos, RADIUS * (1.0 - 0.6 * t), c)
