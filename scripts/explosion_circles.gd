class_name ExplosionCircles
extends Node2D

const LIFETIME := 0.7
const MAX_CIRCLES := 300

var _items: Array[Dictionary] = []

func _enter_tree() -> void:
	GLOBALS.EXPLOSION_CIRCLES = self

func _exit_tree() -> void:
	if GLOBALS.EXPLOSION_CIRCLES == self:
		GLOBALS.EXPLOSION_CIRCLES = null

func _ready() -> void:
	z_index = 60
	set_process(false)

func burst(pos: Vector2, count := 24, speed := 220.0, radius := 7.0) -> void:
	for i in count:
		if _items.size() >= MAX_CIRCLES:
			_items.remove_at(0)
		var dir := Vector2.from_angle(randf() * TAU)          # a random direction each
		_items.append({
			"pos": pos,
			"vel": dir * speed * randf_range(0.4, 1.0),       # different speeds spread them out
			"radius": radius * randf_range(0.6, 1.2),
			"age": 0.0,
		})
	set_process(true)

func _process(delta: float) -> void:
	for i in range(_items.size() - 1, -1, -1):
		var it := _items[i]
		it.age += delta
		it.pos += it.vel * delta
		it.vel *= 1.0 - 2.0 * delta                           # slows down as it flies
		if it.age >= LIFETIME:
			_items.remove_at(i)
	if _items.is_empty():
		set_process(false)
	queue_redraw()

func _draw() -> void:
	for it in _items:
		var t: float = it.age / LIFETIME
		draw_circle(it.pos, it.radius * (1.0 - 0.7 * t), Color(1, 1, 1, 1.0 - t * t))
