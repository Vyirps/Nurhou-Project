extends AbilitySkill

## Ghostly Precision (ability)
## Shrinks the player's hitbox by hitbox_size % (e.g. -30 = 70% of normal) for `duration` seconds.
## Scales the player's "Circle" Area2D, so the hitbox dot (PanelHitbox) shrinks with it.
## Attributes: hitbox_size (%), duration (s).

## How long the shrink / grow back takes.
@export var resize_time := 0.15

var _circle: Node2D
var _base_scale := Vector2.ONE
var _run := 0
var _tween: Tween

func _on_learned() -> void:
	_circle = player.get_node_or_null(^"Circle") as Node2D
	if _circle:
		_base_scale = _circle.scale
	else:
		push_warning("Ghostly Precision: player has no Circle node, nothing to shrink")

func activate() -> void:
	if _circle == null:
		return
	_run += 1
	var run := _run
	var factor := clampf(1.0 + get_value(&"hitbox_size") / 100.0, 0.05, 1.0)
	_resize(_base_scale * factor)
	await get_tree().create_timer(get_value(&"duration"), false).timeout   # false: pauses with the game
	if run != _run or not is_inside_tree():
		return                                   # re-activated meanwhile, that run restores it
	_resize(_base_scale)

func _resize(to: Vector2) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_circle, "scale", to, resize_time)

func _exit_tree() -> void:
	if _circle and is_instance_valid(_circle):
		_circle.scale = _base_scale
