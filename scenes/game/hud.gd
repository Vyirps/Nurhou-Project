class_name HUD
extends Control

const FULL_POWER_START := Vector2(780, 433.5)
const FULL_POWER_END := Vector2(177, 433.5)
const FULL_POWER_SLIDE := 0.4
const FULL_POWER_HOLD := 3.0

@onready var dialogue : DialogueBox = $Overlay/DialogueBox
@onready var bossbar : BossBar = $Overlay/BossBar
@onready var bossbonus : BossBonus = $Overlay/BossBonus
@onready var sidebar : SideBar = $SideBar
@onready var full_power_label: Label = $Overlay/FullPowerLabel
@onready var spellcard: SpellCard = $Overlay/SpellCard
@onready var stageclear: StageClear = $Overlay/StageClear
@onready var stageintro: StageIntro = $Overlay/StageIntro
@onready var deathscreen: DeathScreen = $Overlay/DeathScreen
@onready var skillselection: SkillSelection = $Overlay/SkillSection
@onready var pausemenu: PauseMenu = $Overlay/PauseMenu

var _boss_phase: BossPhase
var _player : BasePlayer
var _full_power_tween: Tween

func _ready() -> void:
	full_power_label.hide()
	
func bind_skills(manager: SkillManager) -> void:
	sidebar.bind_skills(manager)

func unbind_skills() -> void:
	sidebar.unbind_skills()

func bind_player(player: BasePlayer) -> void:
	unbind_player()
	_player = player

	player.lives_changed.connect(sidebar.set_lives)
	player.bombs_changed.connect(sidebar.set_bombs)
	player.power_changed.connect(sidebar.set_power)
	player.graze_changed.connect(sidebar.set_graze)
	player.full_power.connect(show_full_power)
	player.spell_card_cast.connect(spellcard.show_player)
	Score.instance.changed.connect(sidebar.on_score_changed)

	# signals only fire on change, so push the starting values
	sidebar.set_lives(player.health)
	sidebar.set_bombs(player.bombs)
	sidebar.set_power(player.power, player.max_power)
	sidebar.set_graze(player.graze)
	sidebar.on_score_changed(Score.instance.total, 0, Score.Source.STAGE_CLEAR)

func unbind_player() -> void:
	if _player and is_instance_valid(_player):
		_player.lives_changed.disconnect(sidebar.set_lives)
		_player.bombs_changed.disconnect(sidebar.set_bombs)
		_player.power_changed.disconnect(sidebar.set_power)
		_player.graze_changed.disconnect(sidebar.set_graze)
	if Score.instance.changed.is_connected(sidebar.on_score_changed):
		Score.instance.changed.disconnect(sidebar.on_score_changed)
	_player = null

func set_difficulty(type: Difficulty.Type) -> void:
	sidebar.set_difficulty(type)

func load_high_score(player_name: String, difficulty: Difficulty.Type) -> void:
	sidebar.load_high_score(player_name, difficulty)

func set_stage(number: int, is_final := false) -> void:
	sidebar.set_stage(number, is_final)
	
func bind_boss(phase: BossPhase) -> void:
	unbind_boss()
	_boss_phase = phase
	bossbar.bind(phase)
	phase.bonus_earned.connect(bossbonus.show_bonuses)
	phase.spell_card_started.connect(spellcard.show_boss)
	phase.spell_card_ended.connect(spellcard.hide_boss)

func unbind_boss() -> void:
	if _boss_phase and is_instance_valid(_boss_phase):
		if _boss_phase.bonus_earned.is_connected(bossbonus.show_bonuses):
			_boss_phase.bonus_earned.disconnect(bossbonus.show_bonuses)
	_boss_phase = null
	bossbar.unbind()

func show_full_power() -> void:
	if _full_power_tween and _full_power_tween.is_valid():
		_full_power_tween.kill()

	full_power_label.position = FULL_POWER_START
	full_power_label.show()

	_full_power_tween = create_tween()
	_full_power_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_full_power_tween.tween_property(full_power_label, "position", FULL_POWER_END, FULL_POWER_SLIDE)
	_full_power_tween.tween_interval(FULL_POWER_HOLD)
	_full_power_tween.tween_callback(full_power_label.hide)
