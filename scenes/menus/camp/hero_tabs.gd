extends HBoxContainer
## Names of the squad at the top of a hero page, between the keys that change hero.

signal hero_selected(character_id: String)

const _NAME_SIZE := 44
const _KEY_SIZE := 30
const _RESTING := Color(1, 1, 1, 0.5)

var _names: Dictionary = {}  ## character id -> Button


func setup(squad: Array, roster: Dictionary) -> void:
	for child in get_children():
		child.queue_free()
	_names.clear()
	add_theme_constant_override("separation", 20)
	add_child(CampKit.label(_key_name(KEY_Q), _KEY_SIZE, DesignTokens.FLAME_SOFT))
	for i in range(squad.size()):
		var hero: CharacterData = roster.get(squad[i])
		if hero:
			_add_name(hero)
	add_child(CampKit.label(_key_name(KEY_E), _KEY_SIZE, DesignTokens.FLAME_SOFT))


func select(character_id: String) -> void:
	for id in _names:
		_names[id].modulate = Color.WHITE if id == character_id else _RESTING
		_names[id].add_theme_color_override("font_color",
			DesignTokens.FLAME_SOFT if id == character_id else DesignTokens.BONE)


## What is printed on the key at this position of a QWERTY keyboard.
func _key_name(key: Key) -> String:
	if DisplayServer.get_name() == "headless":  # it knows no keyboard
		return OS.get_keycode_string(key)
	var label: Key = DisplayServer.keyboard_get_keycode_from_physical(key)
	return OS.get_keycode_string(label if label != KEY_NONE else key)


func _add_name(hero: CharacterData) -> void:
	var button := Button.new()
	button.text = hero.display_name
	button.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.add_theme_font_override("font", CampKit.TITLE)
	UIThemes.style_button(button, _NAME_SIZE, DesignTokens.BONE)
	button.add_theme_color_override("font_hover_color", DesignTokens.FLAME_PALE)
	button.pressed.connect(func() -> void: hero_selected.emit(hero.id))
	add_child(button)
	_names[hero.id] = button
