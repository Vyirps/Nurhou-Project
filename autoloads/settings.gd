extends Node

signal initial_health_changed(value: int)
signal initial_bombs_changed(value: int)
signal invincible_changed(value: bool)
signal bgm_volume_changed(value: int)
signal sfx_volume_changed(value: int)

const SAVE_PATH := "user://settings.cfg"

const MIN_HEALTH := 1
const MAX_HEALTH := 5
const DEFAULT_HEALTH := 3

const MIN_BOMBS := 0
const MAX_BOMBS := 3
const DEFAULT_BOMBS := 2

const VOLUME_STEP := 10          # percent per left/right press
const DEFAULT_BGM_VOLUME := 100
const DEFAULT_SFX_VOLUME := 100

const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"

var initial_health := DEFAULT_HEALTH:
	set(v):
		initial_health = clampi(v, MIN_HEALTH, MAX_HEALTH)
		initial_health_changed.emit(initial_health)

var initial_bombs := DEFAULT_BOMBS:
	set(v):
		initial_bombs = clampi(v, MIN_BOMBS, MAX_BOMBS)
		initial_bombs_changed.emit(initial_bombs)

# When true the player ignores every hit for the whole run (checked in BasePlayer.take_damage).
var invincible := false:
	set(v):
		invincible = v
		invincible_changed.emit(invincible)

# 0..100 percent. 100% = the bus volume set in default_bus_layout.tres, so the mix is kept.
var bgm_volume := DEFAULT_BGM_VOLUME:
	set(v):
		bgm_volume = clampi(v, 0, 100)
		_apply_bus_volume(MUSIC_BUS, bgm_volume)
		bgm_volume_changed.emit(bgm_volume)

var sfx_volume := DEFAULT_SFX_VOLUME:
	set(v):
		sfx_volume = clampi(v, 0, 100)
		_apply_bus_volume(SFX_BUS, sfx_volume)
		sfx_volume_changed.emit(sfx_volume)

var _base_bus_db := {}           # bus name -> volume_db from the bus layout

func _ready() -> void:
	for bus in [MUSIC_BUS, SFX_BUS]:
		var index := AudioServer.get_bus_index(bus)
		_base_bus_db[bus] = AudioServer.get_bus_volume_db(index) if index != -1 else 0.0
	load_settings()
	_apply_bus_volume(MUSIC_BUS, bgm_volume)
	_apply_bus_volume(SFX_BUS, sfx_volume)

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("gameplay", "initial_health", initial_health)
	cfg.set_value("gameplay", "initial_bombs", initial_bombs)
	cfg.set_value("gameplay", "invincible", invincible)
	cfg.set_value("audio", "bgm_volume", bgm_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.save(SAVE_PATH)

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		initial_health = cfg.get_value("gameplay", "initial_health", DEFAULT_HEALTH)
		initial_bombs = cfg.get_value("gameplay", "initial_bombs", DEFAULT_BOMBS)
		invincible = cfg.get_value("gameplay", "invincible", false)
		bgm_volume = cfg.get_value("audio", "bgm_volume", DEFAULT_BGM_VOLUME)
		sfx_volume = cfg.get_value("audio", "sfx_volume", DEFAULT_SFX_VOLUME)

func _apply_bus_volume(bus: StringName, percent: int) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index == -1:
		return
	var linear := percent / 100.0
	AudioServer.set_bus_mute(index, percent <= 0)        # linear_to_db(0) is -inf, so mute instead
	if percent > 0:
		AudioServer.set_bus_volume_db(index, float(_base_bus_db.get(bus, 0.0)) + linear_to_db(linear))
