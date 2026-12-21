extends Node

const SFX_POOL_SIZE := 12
const SPAM_POOL_SIZE := 12
const DAMAGE_POOL_SIZE := 8   # enemy / boss hit sounds
const POINT_POOL_SIZE := 8    # point, power and gem pickups
const SPAM_COOLDOWN_MSEC := 40

const MENU_NAV_SFX := preload("res://assets/sfx/select.wav")      # menu_nav_*
const MENU_OK_SFX := preload("res://assets/sfx/ok.wav")           # menu_select
const MENU_CANCEL_SFX := preload("res://assets/sfx/cancel.wav")   # menu_back

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_active: AudioStreamPlayer
var _fade_tween: Tween

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_index := 0

var _spam_pool: Array[AudioStreamPlayer] = []
var _damage_pool: Array[AudioStreamPlayer] = []
var _point_pool: Array[AudioStreamPlayer] = []
var _last_spam := {}       # pool -> {stream -> tick of its last play}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # keeps playing while paused
	_music_a = _make_player(&"Music")
	_music_b = _make_player(&"Music")
	_music_active = _music_a
	for i in SFX_POOL_SIZE:
		_sfx_pool.append(_make_player(&"SFX"))
	for i in SPAM_POOL_SIZE:
		_spam_pool.append(_make_player(&"SFX"))
	for i in DAMAGE_POOL_SIZE:
		_damage_pool.append(_make_player(&"SFX"))
	for i in POINT_POOL_SIZE:
		_point_pool.append(_make_player(&"SFX"))

func _make_player(bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p

# ---------- sound effects ----------

func play_sfx(stream: AudioStream, volume_db := 0.0, pitch_variation := 0.0) -> void:
	if stream == null:
		return
	var p := _free_player(_sfx_pool)
	if p == null:
		p = _sfx_pool[_sfx_index]                # steal the next one in order
		_sfx_index = (_sfx_index + 1) % _sfx_pool.size()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	p.play()

# Menu sounds. Menus call these only when the press actually does something.
func play_menu_nav() -> void:
	play_sfx(MENU_NAV_SFX)

func play_menu_ok() -> void:
	play_sfx(MENU_OK_SFX)

func play_menu_cancel() -> void:
	play_sfx(MENU_CANCEL_SFX)

# Frequent sounds: graze, enemy deaths, etc.
func play_spam(stream: AudioStream, volume_db := 0.0, pitch_variation := 0.0) -> void:
	_play_pooled(_spam_pool, &"spam", stream, volume_db, pitch_variation)

# Enemy / boss damage hits: own pool (max DAMAGE_POOL_SIZE at once) so they never crowd out pickups
func play_damage(stream: AudioStream, volume_db := 0.0, pitch_variation := 0.0) -> void:
	_play_pooled(_damage_pool, &"damage", stream, volume_db, pitch_variation)

# Point / power / gem pickups: own pool (max POINT_POOL_SIZE at once)
func play_point(stream: AudioStream, volume_db := 0.0, pitch_variation := 0.0) -> void:
	_play_pooled(_point_pool, &"point", stream, volume_db, pitch_variation)

func _play_pooled(pool: Array[AudioStreamPlayer], key: StringName, stream: AudioStream, volume_db: float, pitch_variation: float) -> void:
	if stream == null:
		return
	var now := Time.get_ticks_msec()
	if not _last_spam.has(key):
		_last_spam[key] = {}
	var last: Dictionary = _last_spam[key]
	if now - last.get(stream, -100000) < SPAM_COOLDOWN_MSEC:
		return                                   # too soon, skip it
	var p := _free_player(pool)
	if p == null:
		return                                   # all busy: drop the sound, never steal
	last[stream] = now
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	p.play()

func _free_player(pool: Array[AudioStreamPlayer]) -> AudioStreamPlayer:
	for p in pool:
		if not p.playing:
			return p
	return null

# ---------- music ----------

func play_music(stream: AudioStream, fade_time := 1.0) -> void:
	if stream == null or (_music_active.stream == stream and _music_active.playing):
		return
	var old := _music_active
	_music_active = _music_b if old == _music_a else _music_a
	_music_a.stream_paused = false
	_music_b.stream_paused = false
	_music_active.stream = stream
	_music_active.volume_db = -80.0
	_music_active.play()

	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween().set_parallel()
	_fade_tween.tween_property(_music_active, "volume_db", 0.0, fade_time)
	_fade_tween.tween_property(old, "volume_db", -80.0, fade_time)
	_fade_tween.chain().tween_callback(old.stop)

# Pauses / resumes the current music where it is (the pause menu uses this).
# Other paused screens (death screen, skill selection) don't call it, so their music keeps playing.
func set_music_paused(on: bool) -> void:
	for p in [_music_a, _music_b]:
		p.stream_paused = on
	if _fade_tween and _fade_tween.is_valid():
		if on:
			_fade_tween.pause()
		else:
			_fade_tween.play()

func stop_music(fade_time := 1.0) -> void:
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(_music_active, "volume_db", -80.0, fade_time)
	_fade_tween.tween_callback(_music_active.stop)

func set_bus_volume(bus: StringName, linear: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index == -1:
		push_warning("No audio bus named %s" % bus)
		return
	AudioServer.set_bus_volume_db(index, linear_to_db(linear))
	AudioServer.set_bus_mute(index, linear <= 0.001)   # linear_to_db(0) is -inf, so mute instead

func get_bus_volume(bus: StringName) -> float:
	var index := AudioServer.get_bus_index(bus)
	return db_to_linear(AudioServer.get_bus_volume_db(index)) if index != -1 else 1.0
