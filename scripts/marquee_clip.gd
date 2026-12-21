class_name MarqueeClip
extends Control
## Holds one Label without passing its width up to the parent container, so a long text can't
## widen the layout. Text that fits is centered; text that doesn't scrolls to the left as a
## carousel: a copy follows behind it, so the name loops around without jumping back.
## Use MarqueeClip.wrap(label) to put an existing Label (from the scene) inside one.

@export var speed := 30.0        # pixels per second
@export var gap := 30.0          # space between the end of the name and its copy
@export var start_pause := 1.0   # seconds held each time the name is back at the start

var label: Label
var _copy: Label                 # trails the label so the loop is seamless
var _offset := 0.0
var _hold := 0.0

# Swaps `target` for a MarqueeClip at the same spot in its parent and moves the label inside it.
static func wrap(target: Label) -> MarqueeClip:
	var parent := target.get_parent()
	var clip := MarqueeClip.new()
	clip.name = String(target.name) + "Clip"
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.size_flags_horizontal = Control.SIZE_FILL
	clip.size_flags_vertical = target.size_flags_vertical
	parent.add_child(clip)
	parent.move_child(clip, target.get_index())
	target.reparent(clip, false)
	clip.label = target
	target.set_anchors_preset(Control.PRESET_TOP_LEFT)
	target.autowrap_mode = TextServer.AUTOWRAP_OFF
	target.clip_text = false
	target.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	clip._copy = target.duplicate() as Label
	clip._copy.name = String(target.name) + "Copy"
	clip.add_child(clip._copy)
	clip.refresh()
	return clip

func _ready() -> void:
	resized.connect(_place)

func set_text(text: String) -> void:
	if label == null:
		return
	label.text = text
	refresh()

# Re-measures the label and restarts the scroll. Call after changing its text, font or color.
func refresh() -> void:
	if label == null:
		return
	label.reset_size()       # shrink to the text's width
	label.size = label.get_combined_minimum_size()
	# only the height is passed up to the container; keep the tallest seen so the layout never jumps
	custom_minimum_size.y = maxf(custom_minimum_size.y, label.size.y)
	_sync_copy()
	_offset = 0.0
	_hold = start_pause
	_place()

func _sync_copy() -> void:
	if _copy == null:
		return
	_copy.text = label.text
	_copy.size = label.size
	if label.has_theme_color_override(&"font_color"):
		_copy.add_theme_color_override(&"font_color", label.get_theme_color(&"font_color"))

func _overflows() -> bool:
	return label.size.x - size.x > 0.5

func _process(delta: float) -> void:
	if label == null:
		return
	if _overflows():
		if _hold > 0.0:
			_hold -= delta
		else:
			var loop := label.size.x + gap
			_offset += speed * delta
			if _offset >= loop:
				_offset -= loop
				_hold = start_pause
	_place()

func _place() -> void:
	if label == null:
		return
	var y := roundf((size.y - label.size.y) * 0.5)
	if _overflows():
		label.position = Vector2(-roundf(_offset), y)
		_copy.position = Vector2(label.position.x + label.size.x + gap, y)
		_copy.visible = true
	else:
		label.position = Vector2(roundf((size.x - label.size.x) * 0.5), y)
		_copy.visible = false
