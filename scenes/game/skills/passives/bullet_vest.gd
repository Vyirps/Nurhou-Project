extends Skill

## Bullet Vest (passive)
## Absorbs `hits` hits. The hits left float above the player's sprite at half alpha and refill
## whenever the player loses a life. A bullet bigger than big_bullet_size tears the vest:
## every hit left is gone and that bullet hurts the player as normal.
## The player moves movement_reduction % slower while this is owned.
## Attributes: hits (x), movement_reduction (%).

## A bullet is "big" when its width or height (sprite size x scale) is over this.
@export var big_bullet_size := Vector2(32, 32)
## Short invincibility (with the usual flicker) after the vest absorbs a hit. 0 turns it off.
@export var hit_grace := 0.5
## Played when the vest absorbs a hit. Leave empty for no sound.
@export var absorb_sfx: AudioStream
@export var font_size := 16
@export var text_color := Color(1, 1, 1, 0.5)
## Gap (px) between the top of the sprite and the text.
@export var text_gap := 2.0

const LABEL_WIDTH := 60.0

var hits_left := 0
var _max_hits := 0
var _label: Label

func _on_learned() -> void:
	_max_hits = int(get_value(&"hits"))
	hits_left = _max_hits
	_make_label()
	player.hit_guards.append(_on_player_hit)
	player.hit.connect(_refill)                  # hit is emitted once a life is actually lost
	_apply_speed()

func _on_level_changed() -> void:
	var new_max := int(get_value(&"hits"))
	hits_left = maxi(hits_left + new_max - _max_hits, 0)   # a level-up adds the new hits right away
	_max_hits = new_max
	_apply_speed()
	_update_label()

func _on_removed() -> void:
	_unhook()

func _exit_tree() -> void:
	_unhook()

func _unhook() -> void:
	if player:
		player.hit_guards.erase(_on_player_hit)
		player.clear_speed_modifier(self)
		if player.hit.is_connected(_refill):
			player.hit.disconnect(_refill)

func _apply_speed() -> void:
	player.set_speed_modifier(self, 1.0 - get_value(&"movement_reduction") / 100.0)

func _refill() -> void:
	hits_left = _max_hits
	_update_label()

func _on_player_hit(info: Dictionary) -> bool:
	if hits_left <= 0:
		return false
	if _is_big_bullet(info):
		hits_left = 0                            # torn: the big bullet goes through
		_update_label()
		return false
	hits_left -= 1
	_update_label()
	if absorb_sfx:
		AudioManager.play_sfx(absorb_sfx)
	if hit_grace > 0.0:
		player._start_invulnerability(hit_grace)
		player._start_flicker(hit_grace)
	return true

# ---------- bullet size ----------

func _is_big_bullet(info: Dictionary) -> bool:
	var volley = info.get("volley")
	if volley == null or not is_instance_valid(volley):
		return false                             # lasers and other hits count as normal hits
	var size := _bullet_size(volley, int(info.get("bullet_index", 0)))
	return size.x > big_bullet_size.x or size.y > big_bullet_size.y

func _bullet_size(volley: Object, index: int) -> Vector2:
	var data: Object = volley.call("get_spawn_data") if volley.has_method("get_spawn_data") else null
	var size := Vector2.ZERO
	for src in [volley, data]:
		if src == null or size != Vector2.ZERO:
			continue
		var tex = src.get("texture_size")
		var frames = src.get("sprite_frames")
		if tex is Vector2 and tex != Vector2.ZERO:
			size = tex
		elif frames is SpriteFrames and _first_frame_size(frames) != Vector2.ZERO:
			size = _first_frame_size(frames)      # texture_size 0 = the size of the first frame
		elif src.get("collision_shape") is Shape2D:
			size = _shape_size(src.get("collision_shape"))
	if volley.has_method("get_bullet_scale"):
		var s = volley.call("get_bullet_scale", index)
		if s is Vector2:
			size *= s
		elif s is float or s is int:
			size *= float(s)
	return size.abs()

func _first_frame_size(frames: SpriteFrames) -> Vector2:
	var anims := frames.get_animation_names()
	if anims.is_empty() or frames.get_frame_count(anims[0]) == 0:
		return Vector2.ZERO
	var tex := frames.get_frame_texture(anims[0], 0)
	return tex.get_size() if tex else Vector2.ZERO

func _shape_size(shape: Shape2D) -> Vector2:
	if shape is CircleShape2D:
		return Vector2.ONE * (shape as CircleShape2D).radius * 2.0
	if shape is RectangleShape2D:
		return (shape as RectangleShape2D).size
	if shape is CapsuleShape2D:
		var cap := shape as CapsuleShape2D
		return Vector2(cap.radius * 2.0, cap.height)
	return Vector2.ZERO

# ---------- hits text ----------

func _make_label() -> void:
	_label = Label.new()
	var settings := LabelSettings.new()
	settings.font_size = font_size
	settings.outline_size = 4
	settings.outline_color = Color(0, 0, 0)
	_label.label_settings = settings
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.modulate = text_color                 # 50% alpha by default
	_label.z_index = 100
	_label.size = Vector2(LABEL_WIDTH, font_size + 8)
	var top := -16.0
	var spr := player.sprite
	if spr and spr.texture:
		var r := spr.get_rect()
		top = spr.position.y + r.position.y * spr.scale.y
	_label.position = Vector2(-LABEL_WIDTH * 0.5, top - text_gap - _label.size.y)
	add_child(_label)
	_update_label()

func _update_label() -> void:
	if _label:
		_label.text = str(hits_left)
