class_name OptionsMenu
extends RefCounted

# Drives the Options panel in menu.tscn: builds the rows from Options/GridContainer,
# colours them, and reads/writes every value through the Settings autoload.
# menu.gd owns it and forwards menu_nav_* / menu_select presses while Options is open.

signal back_requested

const ACTIVE_LABEL_COLOR := Color("d14752")
const INACTIVE_COLOR := Color("ffffff76")
const VALUE_COLOR := Color("ffffff")
const SELECTED_VALUE_COLOR := Color("f5b917")

enum Kind { CHOICE, VOLUME, BUTTON }

var rows: Array[Dictionary] = []
var current := 0

func _init(grid: GridContainer) -> void:
	_add_choice_row(grid.get_node("LifeLabel"), grid.get_node("LifeSelect"),
		_range(Settings.MIN_HEALTH, Settings.MAX_HEALTH),
		func(): return Settings.initial_health,
		func(v): Settings.initial_health = v)

	_add_choice_row(grid.get_node("BombLabel"), grid.get_node("BombSelect"),
		_range(Settings.MIN_BOMBS, Settings.MAX_BOMBS),
		func(): return Settings.initial_bombs,
		func(v): Settings.initial_bombs = v)

	_add_choice_row(grid.get_node("Invincible"), grid.get_node("InvincibleSelect"),
		[true, false],                       # matches the Yes / No labels already in the scene
		func(): return Settings.invincible,
		func(v): Settings.invincible = v,
		false)

	_add_volume_row(grid.get_node("BGMVolumeLabel"), grid.get_node("BGMSelect"),
		func(): return Settings.bgm_volume,
		func(v): Settings.bgm_volume = v)

	_add_volume_row(grid.get_node("SFXVolumeLabel"), grid.get_node("SFXSelect"),
		func(): return Settings.sfx_volume,
		func(v): Settings.sfx_volume = v)

	rows.append({ "kind": Kind.BUTTON, "label": grid.get_node("Back") })

	refresh()

# Called when the panel opens: start on the first tab.
func reset_selection() -> void:
	current = 0
	refresh()

func move_tab(step: int) -> void:
	current = wrapi(current + step, 0, rows.size())
	refresh()

# Returns true when the value actually changed.
func change_value(step: int) -> bool:
	var row := rows[current]
	match row.kind:
		Kind.CHOICE:
			var values: Array = row.values
			var index := values.find(row.getter.call())
			if index == -1:
				index = 0
			var next := clampi(index + step, 0, values.size() - 1)
			if next == index:
				return false
			row.setter.call(values[next])
		Kind.VOLUME:
			var value: int = row.getter.call()
			var next := clampi(value + step * Settings.VOLUME_STEP, 0, 100)
			if next == value:
				return false
			row.setter.call(next)
		_:
			return false
	Settings.save_settings()
	refresh()
	return true

# menu_select: only Back does something. Returns true when it did.
func select() -> bool:
	if rows[current].kind == Kind.BUTTON:
		back_requested.emit()
		return true
	return false

func refresh() -> void:
	for i in rows.size():
		var row := rows[i]
		var active := i == current
		_color(row.label, ACTIVE_LABEL_COLOR if active else INACTIVE_COLOR)

		match row.kind:
			Kind.CHOICE:
				var selected = row.getter.call()
				var values: Array = row.values
				var labels: Array = row.value_labels
				for j in labels.size():
					var is_selected: bool = values[j] == selected
					_color(labels[j], _value_color(active, is_selected))
			Kind.VOLUME:
				var value_label: Label = row.value_label
				value_label.text = "%d%%" % row.getter.call()
				_color(value_label, SELECTED_VALUE_COLOR)   # the shown value is always the selected one

func _value_color(active_tab: bool, selected: bool) -> Color:
	if selected:
		return SELECTED_VALUE_COLOR
	return VALUE_COLOR if active_tab else INACTIVE_COLOR

# populate = true rebuilds the HBox with one Label per value (copied from its first Label);
# false keeps the Labels already in the scene, in order.
func _add_choice_row(label: Label, select_box: HBoxContainer, values: Array,
		getter: Callable, setter: Callable, populate := true) -> void:
	var value_labels: Array = []
	if populate:
		var template := select_box.get_child(0) as Label
		var copy := template.duplicate() as Label
		for child in select_box.get_children():
			select_box.remove_child(child)
			child.queue_free()
		for value in values:
			var l := copy.duplicate() as Label
			l.name = str(value)
			l.text = str(value)
			select_box.add_child(l)
			value_labels.append(l)
		copy.free()
	else:
		for child in select_box.get_children():
			if child is Label:
				value_labels.append(child)
	rows.append({
		"kind": Kind.CHOICE, "label": label, "values": values,
		"value_labels": value_labels, "getter": getter, "setter": setter,
	})

func _add_volume_row(label: Label, value_label: Label, getter: Callable, setter: Callable) -> void:
	rows.append({
		"kind": Kind.VOLUME, "label": label, "value_label": value_label,
		"getter": getter, "setter": setter,
	})

func _color(label: Label, color: Color) -> void:
	label.add_theme_color_override("font_color", color)

func _range(from: int, to: int) -> Array:
	var out := []
	for i in range(from, to + 1):
		out.append(i)
	return out
