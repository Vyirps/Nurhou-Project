class_name DeathEffects
extends Node2D

const LIFETIME := 0.45
const CIRCLE_START := 4.0       # radius when it appears
const CIRCLE_END := 40.0        # radius when it has faded out
const SPARKS := 8
const SPARK_DISTANCE := 40.0
const MAX_EFFECTS := 48          # the oldest are dropped first

var _items: Array[Dictionary] = []

func _enter_tree() -> void:
	GLOBALS.DEATH_EFFECTS = self

func _exit_tree() -> void:
	if GLOBALS.DEATH_EFFECTS == self:
		GLOBALS.DEATH_EFFECTS = null

func _ready() -> void:
	z_index = 50
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD      # bright glow, optional
	material = mat
	set_process(false)

func add_burst(pos: Vector2, color := Color(1.0, 0.55, 0.65), size := 1.0) -> void:
	if _items.size() >= MAX_EFFECTS:
		_items.remove_at(0)
	_items.append({"pos": pos, "age": 0.0, "color": color, "size": size, "spin": randf() * TAU})
	set_process(true)

func _process(delta: float) -> void:
	for i in range(_items.size() - 1, -1, -1):
		_items[i].age += delta
		if _items[i].age >= LIFETIME:
			_items.remove_at(i)
	if _items.is_empty():
		set_process(false)
	queue_redraw()

func _draw() -> void:
	for it in _items:
		var t: float = it.age / LIFETIME
		var e := 1.0 - (1.0 - t) * (1.0 - t)          # ease out: grows fast, then slows
		var s: float = it.size
		var c: Color = it.color

		var circle := c
		circle.a = (1.0 - t) * 0.8
		draw_circle(it.pos, lerpf(CIRCLE_START, CIRCLE_END, e) * s, circle)   # grows outward, no outline

		var spark := Color.WHITE
		spark.a = 1.0 - t
		for k in SPARKS:
			var ang: float = it.spin + TAU * k / SPARKS
			draw_circle(it.pos + Vector2.from_angle(ang) * SPARK_DISTANCE * e * s, lerpf(2.5, 0.5, t) * s, spark)
