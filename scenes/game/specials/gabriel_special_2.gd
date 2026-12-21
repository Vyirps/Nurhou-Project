extends SCHealthPhase
 
# Gabriel's time acceleration.
#
# Wind up (a presentation before anything speeds up):
#   1. The dialogue lines show one at a time in the middle of the play area
#      (each stays for its entry in line_delays, or line_delay, then the next one replaces it).
#   2. After the last line, wait image_wait, then windup_image fades in while sliding
#      from above the play area down to the center (image_slide_time).
#   3. The screen flashes. At the flash's peak the text and image are removed.
#   4. Wait post_flash_delay, then time acceleration starts.
#   While winding up, this card's spawners hold fire if hold_fire_during_windup is on.
#
# Time acceleration (everything ramps from normal to its max over ramp_duration seconds):
#   - the stage background scrolls faster, up to max_scroll_speed,
#   - a dark layer over the background cycles day -> night -> day; one full cycle takes
#     day_night_max_duration at the start and day_night_min_duration at full speed,
#   - the movement target's travel_time shrinks down to min_travel_time (a new value is
#     picked up each time the boss starts its next movement loop),
#   - this card's phase spawners' time_scale rises up to max_time_scale,
#   - the player's skill cooldowns and skill attributes in seconds (suffix "s") are divided
#     by a factor that rises from 1 to max_skill_seconds_divisor (Skill.seconds_divisor).
#
# When the card ends (or the scene is freed) everything is put back. The movement
# resource is duplicated for this card, so other phases sharing it are never changed.
 
@export_group("Wind Up")
@export var dialogue_lines: Array[String] = ["I cry, I pray, mon dieu"]
## Seconds from each line appearing to the next line appearing (fade-in included), so lines
## can follow a song's timing. line_delays[0] is for dialogue_lines[0], and so on. A line
## without an entry here uses line_delay. The last line uses image_wait instead.
@export var line_delays: Array[float] = []
@export_range(0.0, 10.0, 0.05, "suffix:s") var start_delay := 0.5        # wait after the card starts before the first line
@export_range(0.0, 10.0, 0.05, "suffix:s") var line_delay := 1.5         # default for lines with no entry in line_delays
@export_range(0.0, 3.0, 0.05, "suffix:s") var line_fade_time := 0.25     # fade-in of each line
@export_range(0.0, 10.0, 0.05, "suffix:s") var image_wait := 1.0         # from the last line appearing to the image starting
@export var windup_image: Texture2D                                       # leave empty to skip the image
@export var image_scale := Vector2.ONE
@export_range(0.0, 10.0, 0.05, "suffix:s") var image_slide_time := 2.0   # fade + slide from the top to the center
@export_range(0.0, 2.0, 0.01, "suffix:s") var flash_in_time := 0.08
@export_range(0.0, 5.0, 0.01, "suffix:s") var flash_out_time := 0.6
@export var flash_color := Color.WHITE
@export_range(0.0, 10.0, 0.05, "suffix:s") var post_flash_delay := 1.0   # after the flash, wait this long before time acceleration
@export var hold_fire_during_windup := true                               # spawners only start shooting once acceleration starts
 
@export_subgroup("Text Look")
@export var text_font: Font                                               # empty = the project's default font
@export var text_font_size := 40
@export var text_color := Color.WHITE
@export var text_outline_color := Color.BLACK
@export var text_outline_size := 8
@export var overlay_layer := 50                                           # CanvasLayer layer for the text, image and flash
 
@export_group("Time Acceleration")
@export_range(0.1, 120.0, 0.1, "suffix:s") var ramp_duration := 10.0     # everything reaches its max within this many seconds
@export_exp_easing var ramp_curve := 1.0                                  # 1 = linear; >1 starts slow and speeds up
@export var max_scroll_speed := 1200.0                                    # background pixels per second at full speed
@export_range(0.01, 30.0, 0.01, "suffix:s") var min_travel_time := 0.3   # movement travel_time at full speed
@export_range(1.0, 10.0, 0.05) var max_time_scale := 2.5                  # phase spawner time_scale at full speed
@export var bullets_follow_time_scale := true                             # bullets of these spawners speed up too, not just the fire rate
@export_range(1.0, 10.0, 0.05) var max_skill_seconds_divisor := 2.0       # player skill cooldowns and "s" attributes are divided by up to this (1 = off)
@export_range(0.0, 10.0, 0.05, "suffix:s") var restore_time := 0.5      # background speed / darkness ease back after the card
 
@export_subgroup("Day / Night")
@export var night_color := Color(0.02, 0.02, 0.08)
@export_range(0.0, 1.0, 0.01) var night_alpha := 0.6                      # how dark the darkest night gets
@export_range(0.05, 60.0, 0.05, "suffix:s") var day_night_max_duration := 6.0   # one day+night cycle at the start (slowest)
@export_range(0.05, 60.0, 0.05, "suffix:s") var day_night_min_duration := 0.6   # one day+night cycle at full speed (fastest)
 
var _gen := 0
var _holding := false
var _last_action := 0                 # 0 none yet, 1 moving, 2 staying
var _windup_tween: Tween
 
var _ui: CanvasLayer
var _label: Label
var _image: TextureRect
var _flash: ColorRect
 
var _accelerating := false
var _elapsed := 0.0
var _cycle := 0.0
var _night: ColorRect
var _bg: BackgroundController
var _orig_scroll := 0.0
var _orig_movement: MoveTarget
var _orig_travel := 0.0
var _saved_spawners := {}             # spawner -> [time_scale, time_scale_affects_volleys or null]
 
func _ready() -> void:
	set_process(false)
 
func activate(actor: Node2D) -> void:
	# Our own copy of the movement, so changing travel_time never touches a shared resource.
	_orig_movement = movement
	if movement:
		movement = movement.duplicate() as MoveTarget
		_orig_travel = movement.travel_time
	super(actor)
	_gen += 1
	_last_action = 0
	_holding = hold_fire_during_windup
	if _holding:
		_silence_spawners()
	_run_windup()
 
func deactivate() -> void:
	super()
	_shutdown(true)
 
func _exit_tree() -> void:
	_shutdown(false)
 
func moving_action() -> void:
	super()
	_last_action = 1
	if _holding:
		_silence_spawners()
 
func staying_action() -> void:
	super()
	_last_action = 2
	if _holding:
		_silence_spawners()
 
func _silence_spawners() -> void:
	for s in phase_spawners:
		s.spawner.set_shooting_enabled(false)
 
func _release_fire() -> void:
	if not _holding:
		return
	_holding = false
	match _last_action:
		1: moving_action()
		2: staying_action()
		_:
			for s in phase_spawners:
				s.spawner.set_shooting_enabled(true)     # same as HealthPhase.activate
 
# ---------- wind up ----------
 
func _run_windup() -> void:
	_build_ui()
	var view := _ui.get_viewport().get_visible_rect().size
	_windup_tween = create_tween()
	var t := _windup_tween
	if start_delay > 0.0:
		t.tween_interval(start_delay)
 
	var fade := maxf(line_fade_time, 0.001)
	var count := dialogue_lines.size()
	for i in count:
		var wait := image_wait if i == count - 1 else (line_delays[i] if i < line_delays.size() else line_delay)
		t.tween_callback(_show_line.bind(dialogue_lines[i]))
		t.tween_property(_label, "modulate:a", 1.0, minf(fade, maxf(wait, 0.001))).from(0.0)
		if wait > fade:
			t.tween_interval(wait - fade)               # the delay counts from the line appearing
 
	if count == 0 and image_wait > 0.0:
		t.tween_interval(image_wait)
 
	if windup_image:
		var img_size := windup_image.get_size() * image_scale
		_image.size = img_size
		var end_pos := (view - img_size) / 2.0
		_image.position = Vector2(end_pos.x, -img_size.y)    # just above the play area
		t.tween_callback(_image.show)
		t.tween_property(_image, "modulate:a", 1.0, maxf(image_slide_time, 0.001)).from(0.0)
		t.parallel().tween_property(_image, "position", end_pos, maxf(image_slide_time, 0.001)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
 
	t.tween_callback(_flash.show)
	t.tween_property(_flash, "color:a", 1.0, maxf(flash_in_time, 0.001)).from(0.0)
	t.tween_callback(_clear_windup_visuals)
	t.tween_property(_flash, "color:a", 0.0, maxf(flash_out_time, 0.001))
	t.tween_callback(_free_ui)
	if post_flash_delay > 0.0:
		t.tween_interval(post_flash_delay)
	t.tween_callback(_start_acceleration.bind(_gen))
 
func _build_ui() -> void:
	_free_ui()
	_ui = CanvasLayer.new()
	_ui.name = "TimeAccelWindUp"
	_ui.layer = overlay_layer
	add_child(_ui)                               # this phase lives in the play area SubViewport
 
	_image = TextureRect.new()
	_image.texture = windup_image
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_image.modulate.a = 0.0
	_image.hide()
	_ui.add_child(_image)
 
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if text_font:
		_label.add_theme_font_override(&"font", text_font)
	_label.add_theme_font_size_override(&"font_size", text_font_size)
	_label.add_theme_color_override(&"font_color", text_color)
	_label.add_theme_color_override(&"font_outline_color", text_outline_color)
	_label.add_theme_constant_override(&"outline_size", text_outline_size)
	_label.modulate.a = 0.0
	_ui.add_child(_label)
 
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(flash_color, 0.0)
	_flash.hide()
	_ui.add_child(_flash)
 
func _show_line(line: String) -> void:
	_label.text = line
 
func _clear_windup_visuals() -> void:
	if is_instance_valid(_label):
		_label.hide()
	if is_instance_valid(_image):
		_image.hide()
 
func _free_ui() -> void:
	if _ui and is_instance_valid(_ui):
		_ui.queue_free()
	_ui = null
	_label = null
	_image = null
	_flash = null
 
# ---------- time acceleration ----------
 
func _start_acceleration(gen: int) -> void:
	if not _active or gen != _gen:
		return
	_release_fire()
 
	_bg = controller.background if controller else null
	if _bg and is_instance_valid(_bg):
		_orig_scroll = _bg.scroll_speed
		_night = ColorRect.new()
		_night.name = "TimeAccelNight"
		_night.set_anchors_preset(Control.PRESET_FULL_RECT)
		_night.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_night.color = Color(night_color, 0.0)
		_bg.add_child(_night)                    # last child, so it covers the stage and spell card backgrounds only
 
	_saved_spawners.clear()
	for s in phase_spawners:
		var sp := s.spawner
		if sp == null or not ("time_scale" in sp):
			continue
		var follow = sp.get("time_scale_affects_volleys") if "time_scale_affects_volleys" in sp else null
		_saved_spawners[sp] = [sp.get("time_scale"), follow]
		if follow != null:
			sp.set("time_scale_affects_volleys", bullets_follow_time_scale)
 
	_elapsed = 0.0
	_cycle = 0.0
	_accelerating = true
	set_process(true)
 
func _process(delta: float) -> void:
	if not _accelerating:
		return
	_elapsed += delta
	var k := ease(clampf(_elapsed / ramp_duration, 0.0, 1.0), ramp_curve)
 
	if _bg and is_instance_valid(_bg):
		_bg.scroll_speed = lerpf(_orig_scroll, max_scroll_speed, k)
 
	if movement:
		movement.travel_time = lerpf(_orig_travel, min_travel_time, k)
 
	for sp in _saved_spawners:
		if is_instance_valid(sp):
			sp.set("time_scale", lerpf(_saved_spawners[sp][0], max_time_scale, k))

	Skill.seconds_divisor = lerpf(1.0, max_skill_seconds_divisor, k)
 
	if _night and is_instance_valid(_night):
		var period := maxf(lerpf(day_night_max_duration, day_night_min_duration, k), 0.05)
		_cycle = fmod(_cycle + delta / period, 1.0)
		var dark := 0.5 - 0.5 * cos(TAU * _cycle)       # 0 = day, 1 = night, starts at day
		_night.color.a = night_alpha * dark
 
# ---------- shutdown ----------
 
func _shutdown(animated: bool) -> void:
	_gen += 1
	_holding = false
	_accelerating = false
	set_process(false)
	if _windup_tween and _windup_tween.is_valid():
		_windup_tween.kill()
	_windup_tween = null
	_free_ui()
 
	for sp in _saved_spawners:
		if is_instance_valid(sp):
			sp.set("time_scale", _saved_spawners[sp][0])
			if _saved_spawners[sp][1] != null:
				sp.set("time_scale_affects_volleys", _saved_spawners[sp][1])
	_saved_spawners.clear()
	Skill.seconds_divisor = 1.0
 
	if _orig_movement:
		movement = _orig_movement                  # back to the untouched original
		_orig_movement = null
 
	var anim := animated and restore_time > 0.0
	if _bg and is_instance_valid(_bg):
		if anim:
			_bg.create_tween().tween_property(_bg, "scroll_speed", _orig_scroll, restore_time)
		else:
			_bg.scroll_speed = _orig_scroll
	_bg = null
 
	if _night and is_instance_valid(_night):
		if anim:
			var t := _night.create_tween()
			t.tween_property(_night, "color:a", 0.0, restore_time)
			t.tween_callback(_night.queue_free)
		else:
			_night.queue_free()
	_night = null
 
