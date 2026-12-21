class_name SkillManager
extends Node

signal ability_added(index: int, skill: AbilitySkill)
signal passive_added(index: int, skill: Skill)

const MAX_ABILITIES := 3
const MAX_PASSIVES := 1

@export var skill_pool: Array[SkillData] = []   # every skill the selection screen can offer
@export var rerolls := 3                         # rerolls left this run (X on the skill selection screen)

var player: BasePlayer
var dialogue: DialogueBox          # abilities can't be used while this is playing
var abilities: Array[AbilitySkill] = []
var passives: Array[Skill] = []

func setup(p_player: BasePlayer) -> void:
	player = p_player
	abilities.clear()
	passives.clear()

func take(data: SkillData) -> void:
	var owned := find(data)
	if owned:
		owned.level_up()
		return
	var skill := data.scene.instantiate() as Skill
	player.add_child(skill)          # _ready() runs here, so @onready vars resolve
	skill.learn(data, player)
	if skill is AbilitySkill:
		abilities.append(skill)
		ability_added.emit(abilities.size() - 1, skill)
	else:
		passives.append(skill)
		passive_added.emit(passives.size() - 1, skill)

func find(data: SkillData) -> Skill:
	for s in (abilities if data is AbilityData else passives):
		if s.data == data:
			return s
	return null

func level_of(data: SkillData) -> int:
	var s := find(data)
	return s.level if s else 0

# Up to `count` random offers from `pool`. Skills in `avoid` (e.g. the ones on screen before a reroll)
# are only used to fill the gaps when there aren't enough other skills.
func get_choices(pool: Array[SkillData], count := 2, avoid: Array[SkillData] = []) -> Array[SkillData]:
	var options: Array[SkillData] = []
	for d in pool:
		var owned := find(d)
		if owned:
			if not owned.is_maxed():
				options.append(d)
		elif d is AbilityData and abilities.size() < MAX_ABILITIES:
			options.append(d)
		elif d is PassiveData and passives.size() < MAX_PASSIVES:
			options.append(d)
	var fresh := options.filter(func(d): return not avoid.has(d))
	var stale := options.filter(func(d): return avoid.has(d))
	fresh.shuffle()
	stale.shuffle()
	options.assign(fresh + stale)
	if options.size() > count:
		options.resize(count)
	return options

func _unhandled_input(event: InputEvent) -> void:
	if dialogue and dialogue.is_playing():
		return
	for i in abilities.size():
		if event.is_action_pressed("ability_%d" % (i + 1)):
			abilities[i].try_activate()
