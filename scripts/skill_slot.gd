class_name SkillSlot
extends VBoxContainer

@export var icon: TextureRect
@export var level_label: Label
@export var cd_panel: Control      # empty on passives
@export var time_left: Label       # empty on passives
@export var name_label: Label      # AbilityName / PassiveName; found by node name when left empty
var empty_icon: Texture2D = preload("res://assets/general/empty_skill.png")

var _skill: Skill
var _name_clip: MarqueeClip
var _name_default_color := Color.WHITE

func _ready() -> void:
	if name_label == null:
		name_label = get_node_or_null(^"AbilityName") as Label
	if name_label == null:
		name_label = get_node_or_null(^"PassiveName") as Label
	if name_label:
		_name_default_color = name_label.get_theme_color(&"font_color")
		# long names scroll inside a clip instead of widening the slot
		_name_clip = MarqueeClip.wrap(name_label)
	clear()

func bind(skill: Skill) -> void:
	_disconnect()
	_skill = skill
	skill.changed.connect(_refresh)
	skill.tree_exiting.connect(clear)
	_refresh()

func clear() -> void:
	_disconnect()
	_skill = null
	icon.texture = empty_icon
	level_label.text = "N/A"
	level_label.show()
	_set_name("", _name_default_color)
	if cd_panel:
		cd_panel.hide()
	set_process(false)

func _disconnect() -> void:
	if _skill and is_instance_valid(_skill):
		if _skill.changed.is_connected(_refresh):
			_skill.changed.disconnect(_refresh)
		if _skill.tree_exiting.is_connected(clear):
			_skill.tree_exiting.disconnect(clear)

func _refresh() -> void:
	icon.texture = _skill.data.icon
	_set_name(_skill.data.display_name, _skill.data.get_role_color())
	level_label.text = "MAX" if _skill.is_maxed() else "Level %d" % _skill.level
	set_process(cd_panel != null)

func _process(_delta: float) -> void:
	var left := (_skill as AbilitySkill).cooldown_left
	cd_panel.visible = left > 0.0
	if left > 0.0:
		time_left.text = "%.1f" % left

func _set_name(text: String, color: Color) -> void:
	if name_label == null:
		return
	name_label.add_theme_color_override(&"font_color", color)
	if _name_clip:
		_name_clip.set_text(text)
	else:
		name_label.text = text
