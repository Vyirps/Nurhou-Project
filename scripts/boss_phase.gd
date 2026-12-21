class_name BossPhase
extends Node

signal finished
signal time_changed(time_left: float)
signal health_changed(health: int, max_health: int)
signal health_phase_changed(index: int)
signal invulnerability_changed(on: bool)
signal spell_card_started(sc: SCHealthPhase)
signal spell_card_ended
signal bonus_earned(sc: SCHealthPhase, captured: bool)

@export var health_phases: Array[HealthPhase]
@export var phase_invulnerable_sec := 3.0
@export var boss_bgm : AudioStream

@onready var spell_card_sfx : AudioStream = preload("res://assets/sfx/spell_card.wav")
@onready var time_sfx : AudioStream = preload("res://assets/sfx/timeout.wav")

const WARNING_SECONDS := 10

var _last_second := -1

var health := 0
var max_health := 0
var _thresholds: Array[int] = []
var boss: Boss
var invulnerable := false
var bonus = true
var _between_phases := false

var _current := -1
var _inv_tween: Tween
var time_left := 0.0

func _ready() -> void:
	set_process(false)

func activate(p_boss: Boss) -> void:
	boss = p_boss
	_build_pool()
	var player := boss.controller.player
	AudioManager.play_music(boss_bgm)
	if not player.hit.is_connected(_remove_bonus):
		player.hit.connect(_remove_bonus)
	if not player.spell_card_cast.is_connected(_on_player_bombed):
		player.spell_card_cast.connect(_on_player_bombed)    # bombing loses the extra bonus, like getting hit
	for p in health_phases:
		p.deactivate()
	_current = -1
	if health_phases.is_empty():
		finished.emit()
		return
	health = max_health
	health_changed.emit(health, max_health)
	_set_health_phase(0, false)

func _build_pool() -> void:
	max_health = 0
	for p in health_phases:
		max_health += p.health
	_thresholds.resize(health_phases.size())
	var running := 0
	for i in range(health_phases.size() - 1, -1, -1):
		_thresholds[i] = running
		running += health_phases[i].health

func deactivate() -> void:
	if boss and boss.controller and boss.controller.player.hit.is_connected(_remove_bonus):
		boss.controller.player.hit.disconnect(_remove_bonus)
	if boss and boss.controller and boss.controller.player.spell_card_cast.is_connected(_on_player_bombed):
		boss.controller.player.spell_card_cast.disconnect(_on_player_bombed)
	_deactivate_current()
	_current = -1
	if _inv_tween and _inv_tween.is_valid():
		_inv_tween.kill()
	_set_invulnerable(false)

func take_damage(amount: int) -> int:
	if invulnerable or _current < 0 or health <= 0:
		return 0
	var floor_health := _thresholds[_current]
	var dealt := mini(amount, health - floor_health)    # overflow past the threshold is discarded
	health -= dealt
	health_changed.emit(health, max_health)
	if health <= floor_health:
		_advance()
	return dealt

func _remove_bonus() -> void:
	bonus = false

func _on_player_bombed(_image: Texture2D, _title: String) -> void:
	_remove_bonus()
	
func _set_health_phase(i: int, with_invulnerability: bool) -> void:
	_deactivate_current()
	_current = i
	if _current != 0:
		boss._move_to(Boss.CENTER_POSITION)
	time_left = health_phases[i].time_limit
	_last_second = ceili(time_left)
	bonus = health_phases[i] is SCHealthPhase
	set_process(time_left > 0.0)
	time_changed.emit(time_left)
	health_phase_changed.emit(i)
	if health_phases[i] is SCHealthPhase:
		spell_card_started.emit(health_phases[i])
		AudioManager.play_sfx(spell_card_sfx)
		if health_phases[i].spell_card_bgm != null:
			AudioManager.play_music(health_phases[i].spell_card_bgm)
	if with_invulnerability:
		_start_invulnerability()
		await _inv_tween.finished
	
	health_phases[i].activate(boss)
	time_left = health_phases[i].time_limit
	_last_second = ceili(time_left)

func _award_bonus() -> void:
	if _current < 0 or _current >= health_phases.size():
		return
	var ended := health_phases[_current]
	PointDrops.convert_bullets(boss.controller.player)
	if ended is SCHealthPhase:
		Score.add(ended.spell_card_bonus, Score.Source.SPELL_BONUS)
		if bonus:
			Score.add(ended.spell_card_extra_bonus, Score.Source.SPELL_EXTRA)
		bonus_earned.emit(ended, bonus)
		bonus = false
		PointDrops.queue_drop(boss.global_position, Vector2i(8, 8), Vector2i(0, 0))
		
# Burst at the boss when a spell card ends, unless that was the boss's very last health phase
# (Boss.on_death plays its own bursts then).
func _spell_card_end_burst() -> void:
	if _current < 0 or _current >= health_phases.size():
		return
	if not health_phases[_current] is SCHealthPhase:
		return
	var last_health_phase := _current + 1 >= health_phases.size()
	if last_health_phase and boss.phases_remaining() <= 0:
		return
	GLOBALS.DEATH_EFFECTS.add_burst(boss.global_position, Color.WHITE, 10.0)

func _deactivate_current() -> void:
	set_process(false)
	if _current >= 0 and _current < health_phases.size():
		if health_phases[_current] is SCHealthPhase:
			spell_card_ended.emit()
		health_phases[_current].deactivate()

func _process(delta: float) -> void:
	if invulnerable:
		return
	time_left = maxf(time_left - delta, 0.0)

	var second := ceili(time_left)
	if second != _last_second:
		_last_second = second
		time_changed.emit(time_left)
		if second > 0 and second <= WARNING_SECONDS:
			AudioManager.play_sfx(time_sfx)

	if time_left <= 0.0:
		set_process(false)
		_advance()

func _advance() -> void:
	_award_bonus()
	_spell_card_end_burst()
	if _current + 1 >= health_phases.size():
		_deactivate_current()
		_current = -1
		finished.emit()
		return
	health = _thresholds[_current]                      # a timeout skips the phase's remaining health
	health_changed.emit(health, max_health)
	_set_health_phase(_current + 1, true)

func _start_invulnerability() -> void:
	_set_invulnerable(true)
	if _inv_tween and _inv_tween.is_valid():
		_inv_tween.kill()
	_inv_tween = create_tween()
	_inv_tween.tween_interval(phase_invulnerable_sec)
	_inv_tween.tween_callback(_set_invulnerable.bind(false))

func _set_invulnerable(on: bool) -> void:
	if invulnerable == on:
		return
	invulnerable = on
	invulnerability_changed.emit(on)
