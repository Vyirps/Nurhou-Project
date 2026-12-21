class_name DialogueBox
extends Control

signal finished

const PLAYER_HIDDEN := Vector2(-384, 384)
const PLAYER_SHOWN := Vector2(0, 384)
const PLAYER_BACK := Vector2(-20, 404)
const BOSS_HIDDEN := Vector2(780, 384)
const BOSS_SHOWN := Vector2(512, 384)
const BOSS_BACK := Vector2(532, 404)
const DIM_ALPHA := 0.5
const DIM_TIME := 0.2

const PANEL_HEIGHT := 115.0
const SLIDE_TIME := 0.8
const PANEL_TIME := 0.25
const FADE_TIME := 0.2
const ADVANCE_COOLDOWN_MSEC := 500

@onready var player_portrait: TextureRect = $PlayerPortrait
@onready var boss_portrait: TextureRect = $BossPortrait
@onready var text_panel: PanelContainer = $TextPanel
@onready var dialogue_label: Label = $TextPanel/MarginContainer/Dialogue
@onready var boss_desc: Label = $BossLabel/BossDesc
@onready var boss_name: Label = $BossLabel/BossName

var _lines: Array[Dialogue] = []
var _index := 0
var _player_char: CharacterData
var _boss_char: CharacterData
var _previous := -1
var _seen := {Dialogue.Speaker.PLAYER: false, Dialogue.Speaker.BOSS: false}
var _active := false
var _busy := false
var _next_allowed_msec := 0
var _dim_tweens := {}

func _ready() -> void:
	#process_mode = Node.PROCESS_MODE_ALWAYS
	hide()

# ---------- start ----------

func play(entry: BossDialogueEntry, lines: Array[Dialogue],
		player_char: CharacterData, boss_char: CharacterData,
		transition := true) -> void:
	if _active:
		return
	if lines.is_empty():
		finished.emit()
		return
	_lines = lines
	_index = 0
	_player_char = player_char
	_boss_char = boss_char
	_previous = -1
	_seen[Dialogue.Speaker.PLAYER] = false
	_seen[Dialogue.Speaker.BOSS] = false
	_active = true
	_busy = true
	show()
	await _open(entry, transition)
	_busy = false
	_next_allowed_msec = Time.get_ticks_msec() + ADVANCE_COOLDOWN_MSEC

func _open(entry: BossDialogueEntry, transition: bool) -> void:
	var d := _lines[0]
	var s: int = d.speaker

	# start from the hidden state
	player_portrait.position = PLAYER_HIDDEN
	boss_portrait.position = BOSS_HIDDEN
	text_panel.size.y = 0.0
	dialogue_label.modulate.a = 0.0
	boss_desc.modulate.a = 0.0
	boss_name.modulate.a = 0.0
	
	player_portrait.modulate.a = 1.0          # reset from the last dialogue
	boss_portrait.modulate.a = 1.0

	# 1. portrait of the first speaker, 7. boss texts
	_set_portrait(d)
	dialogue_label.text = d.text
	boss_desc.text = entry.boss_desc
	boss_name.text = entry.boss_name
	_seen[s] = true
	_previous = s

	# 2. slide the speaker in, 6. fade the boss labels in
	_slide(s, _hidden(s), _shown(s))
	_fade_boss_labels(1.0)

	# 3. panel grows (or snaps)
	if transition:
		var panel := _new_tween()
		panel.tween_property(text_panel, "size:y", PANEL_HEIGHT, PANEL_TIME)
		await panel.finished
	else:
		text_panel.size.y = PANEL_HEIGHT

	# 4. dialogue text fades in
	await _fade_dialogue(1.0).finished

# ---------- next line ----------

func _unhandled_input(event: InputEvent) -> void:
	if not _active or _busy or not event.is_action_pressed(&"menu_select"):
		return
	get_viewport().set_input_as_handled()
	if Time.get_ticks_msec() < _next_allowed_msec:
		return
	_next_allowed_msec = Time.get_ticks_msec() + ADVANCE_COOLDOWN_MSEC
	_advance()

func _advance() -> void:
	_index += 1
	if _index >= _lines.size():
		_close()
	else:
		_show_line()

func _show_line() -> void:
	var d := _lines[_index]
	var s: int = d.speaker

	_set_portrait(d)                                             # 1

	if _previous != -1 and _previous != s:                       # 2
		_slide(_previous, _shown(_previous), _back(_previous))

	if not _seen[s]:                                             # 3
		_slide(s, _hidden(s), _shown(s))
		_seen[s] = true
	elif _previous != s:                                         # 4
		_slide(s, _back(s), _shown(s))

	dialogue_label.modulate.a = 0.0                              # 5 + 6
	dialogue_label.text = d.text
	_fade_dialogue(1.0)

	_previous = s
	_focus(s)

# ---------- finish ----------

func _close() -> void:
	_busy = true
	await _fade_dialogue(0.0).finished

	var t := _new_tween().set_parallel()
	for s in _seen:
		if _seen[s]:
			t.tween_property(_portrait(s), "position", _hidden(s), SLIDE_TIME)
	t.tween_property(text_panel, "size:y", 0.1, PANEL_TIME)
	t.tween_property(boss_desc, "modulate:a", 0.0, FADE_TIME)
	t.tween_property(boss_name, "modulate:a", 0.0, FADE_TIME)
	await t.finished

	hide()
	_active = false
	_busy = false
	finished.emit()

func is_playing() -> bool:
	return _active

# ---------- helpers ----------

func _set_portrait(d: Dialogue) -> void:
	var who := _player_char if d.speaker == Dialogue.Speaker.PLAYER else _boss_char
	_portrait(d.speaker).texture = who.emotions.get_portrait(d.emotion)

func _new_tween() -> Tween:
	var t := create_tween()
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return t

func _slide(s: int, from: Vector2, to: Vector2) -> Tween:
	var t := _new_tween()
	t.tween_property(_portrait(s), "position", to, SLIDE_TIME).from(from)
	return t

func _fade_dialogue(to: float) -> Tween:
	var t := _new_tween()
	t.tween_property(dialogue_label, "modulate:a", to, FADE_TIME)
	return t

func _fade_boss_labels(to: float) -> Tween:
	var t := _new_tween().set_parallel()
	t.tween_property(boss_desc, "modulate:a", to, FADE_TIME)
	t.tween_property(boss_name, "modulate:a", to, FADE_TIME)
	return t

func _focus(speaker: int) -> void:
	for s in [Dialogue.Speaker.PLAYER, Dialogue.Speaker.BOSS]:
		if _dim_tweens.has(s) and _dim_tweens[s].is_valid():
			_dim_tweens[s].kill()
		var t := _new_tween()
		t.tween_property(_portrait(s), "modulate:a", 1.0 if s == speaker else DIM_ALPHA, DIM_TIME)
		_dim_tweens[s] = t
		
func _portrait(s: int) -> TextureRect:
	return player_portrait if s == Dialogue.Speaker.PLAYER else boss_portrait

func _hidden(s: int) -> Vector2:
	return PLAYER_HIDDEN if s == Dialogue.Speaker.PLAYER else BOSS_HIDDEN

func _shown(s: int) -> Vector2:
	return PLAYER_SHOWN if s == Dialogue.Speaker.PLAYER else BOSS_SHOWN

func _back(s: int) -> Vector2:
	return PLAYER_BACK if s == Dialogue.Speaker.PLAYER else BOSS_BACK
