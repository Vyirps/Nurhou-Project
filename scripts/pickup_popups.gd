class_name PickupPopups
extends Node2D

const LIFETIME := 1.0
const RISE := 5.0
const MAX_POPUPS := 64       # oldest are dropped first, so a mass pickup can't flood the screen

@export var font_size := 14
@export var color := Color.WHITE

var _items: Array[Dictionary] = []
var _font: Font

func _ready() -> void:
	_font = ThemeDB.fallback_font          # or assign your own font here
	z_index = 100                          # draws above bullets
	set_process(false)

func add_popup(pos: Vector2, text: String, col := color) -> void:
	if _items.size() >= MAX_POPUPS:
		_items.remove_at(0)
	_items.append({"pos": pos, "text": text, "age": 0.0, "color": col})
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
		var c: Color = it.color
		c.a = 1.0 - t * t                                   # holds, then fades quickly
		var p: Vector2 = it.pos + Vector2(-40.0, -RISE * t) # -40 centers it in the 80 px box below
		draw_string_outline(_font, p, it.text, HORIZONTAL_ALIGNMENT_CENTER, 80.0, font_size, 3, Color(0, 0, 0, c.a))
		draw_string(_font, p, it.text, HORIZONTAL_ALIGNMENT_CENTER, 80.0, font_size, c)
