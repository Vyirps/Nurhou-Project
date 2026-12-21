extends Skill

## Critical Petal (passive)
## Each of the player's bullets that hits an enemy or boss has a crit_chance % chance to deal
## (100 + crit_dmg) % damage. crit_dmg 50 = 1.5x. A crit shows a small red bolt burst where it hit.
## The player moves movement_reduction % slower while this is owned.
## Attributes: crit_chance (%), crit_dmg (%), movement_reduction (%). Bomb bullets never crit.

@export var bolt_color := Color(1.0, 0.25, 0.25)
@export var bolt_length := 18.0      # px each bolt reaches from the hit point
@export var bolt_count := 5

var _bolts: BoltBursts

func _on_learned() -> void:
	_bolts = BoltBursts.new()
	_bolts.color = bolt_color
	_bolts.length = bolt_length
	_bolts.count = bolt_count
	add_child(_bolts)
	player.hit_damage_mods.append(_on_hit)
	_apply_speed()

func _on_level_changed() -> void:
	_apply_speed()

func _on_removed() -> void:
	_unhook()

func _exit_tree() -> void:
	_unhook()

func _unhook() -> void:
	if player:
		player.hit_damage_mods.erase(_on_hit)
		player.clear_speed_modifier(self)

func _apply_speed() -> void:
	player.set_speed_modifier(self, 1.0 - get_value(&"movement_reduction") / 100.0)

func _on_hit(amount: int, _target: Node, at: Vector2) -> int:
	if randf() * 100.0 >= get_value(&"crit_chance"):
		return amount
	_bolts.add(at)
	return maxi(1, roundi(amount * (1.0 + get_value(&"crit_dmg") / 100.0)))

# Small red lightning bursts drawn in playfield coordinates (top_level, so they stay where the
# hit happened instead of following the player this skill is attached to).
class BoltBursts extends Node2D:
	const LIFETIME := 0.25
	const MAX_BURSTS := 48

	var color := Color(1.0, 0.25, 0.25)
	var length := 18.0
	var count := 5
	var _items: Array[Dictionary] = []

	func _ready() -> void:
		top_level = true
		global_position = Vector2.ZERO
		z_index = 60
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat
		set_process(false)

	func add(pos: Vector2) -> void:
		if _items.size() >= MAX_BURSTS:
			_items.remove_at(0)
		var bolts: Array[PackedVector2Array] = []
		var start := randf() * TAU
		for k in count:
			var ang := start + TAU * k / count + randf_range(-0.3, 0.3)
			var dir := Vector2.from_angle(ang)
			var side := dir.orthogonal()
			var pts := PackedVector2Array([Vector2.ZERO])
			var segs := 3
			for j in range(1, segs + 1):
				var t := float(j) / segs
				var jitter := 0.0 if j == segs else randf_range(-0.35, 0.35) * length / segs
				pts.append(dir * length * t * randf_range(0.8, 1.1) + side * jitter)
			bolts.append(pts)
		_items.append({"pos": pos, "age": 0.0, "bolts": bolts})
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
			var grow := 0.6 + 0.4 * (1.0 - (1.0 - t) * (1.0 - t))   # snaps out, then holds
			var c := color
			c.a = 1.0 - t
			var core := Color(1.0, 0.85, 0.85, c.a)
			var flash := color
			flash.a = (1.0 - t) * 0.6
			draw_circle(it.pos, lerpf(6.0, 2.0, t), flash)
			for pts: PackedVector2Array in it.bolts:
				var moved := PackedVector2Array()
				for p in pts:
					moved.append(it.pos + p * grow)
				draw_polyline(moved, c, 2.5)
				draw_polyline(moved, core, 1.0)
