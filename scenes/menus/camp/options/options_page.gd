extends Control
## Options of the game menu and of the main menu: save, load, settings, leave.
## One word for each section at the top, its page under it.

signal message_requested(text: String)
signal hints_changed(text: String)
## A game was saved; `at` is where to throw sparks.
signal saved(at: Vector2)

enum Section { SAVE, LOAD, SCREEN, SOUND, KEYS, LEAVE }

## Panels under the page, on the left and on the right (CampPanel), and its margin.
const PANELS := Vector2(925.0, 640.0)
const SIDE := 80.0
const _SettingsPage := preload("res://scenes/menus/camp/options/settings_page.gd")
const _SavesPage := preload("res://scenes/menus/camp/options/saves_page.gd")
const _LeavePage := preload("res://scenes/menus/camp/options/leave_page.gd")
const _MAIN_MENU := "res://scenes/main_menu/main_menu.tscn"
const _TOP := 84.0
const _NAMES := {
	Section.SAVE: "Save",
	Section.LOAD: "Load",
	Section.SCREEN: "Screen",
	Section.SOUND: "Sound",
	Section.KEYS: "Keys",
	Section.LEAVE: "Leave",
}
const _HINTS := {
	Section.SAVE: "Up / Down  choose     Enter  save     Delete  erase",
	Section.LOAD: "Up / Down  choose     Left / Right  earlier saves     Enter  load     Delete  erase",
	Section.SCREEN: "Up / Down  choose     Left / Right  change",
	Section.SOUND: "Up / Down  choose     Left / Right  change",
	Section.KEYS: "Up / Down  choose     Enter  new key",
	Section.LEAVE: "Up / Down  choose     Enter  leave",
}

var section: int = -1

var _sections: Array[int] = []
var _leaves_unsaved: bool = false  ## warned once that the save failed
var _tabs: Dictionary = {}  ## Section -> BrushButton
var _settings: Control = _SettingsPage.new()
var _saves: Control = _SavesPage.new()
var _leave: Control = _LeavePage.new()


## `sections`: the ones that make sense here, in order.
func setup(sections: Array[int]) -> void:
	_sections = sections
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_make_tabs())
	for page in [_saves, _settings, _leave]:
		add_child(page)
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		page.offset_top = _TOP
		page.visible = false
	for page in [_saves, _settings]:
		page.message_requested.connect(message_requested.emit)
	_saves.saved.connect(saved.emit)
	_saves.loaded.connect(_enter_game)
	_leave.chosen.connect(_leave_game)


func _make_tabs() -> HBoxContainer:
	var bar: HBoxContainer = UiKit.hbox(DesignTokens.GAP_XL)
	bar.add_child(CampKit.label(CampKit.key_name(KEY_Q), 26, DesignTokens.FLAME_SOFT))
	for id in _sections:
		var tab := BrushButton.new(_NAMES[id], 28)
		tab.pressed.connect(open.bind(id))
		bar.add_child(tab)
		_tabs[id] = tab
	bar.add_child(CampKit.label(CampKit.key_name(KEY_E), 26, DesignTokens.FLAME_SOFT))
	return bar


func open(to: int) -> void:
	section = to
	_leaves_unsaved = false
	for id in _tabs:
		_tabs[id].light(id == to)
	_saves.visible = to in [Section.SAVE, Section.LOAD]
	_settings.visible = to in [Section.SCREEN, Section.SOUND, Section.KEYS]
	_leave.visible = to == Section.LEAVE
	if _saves.visible:
		_saves.open(to == Section.SAVE)
	elif _settings.visible:
		_settings.show_section(to - Section.SCREEN)
	hints_changed.emit("%s / %s  section     %s" % [
		CampKit.key_name(KEY_Q), CampKit.key_name(KEY_E), _HINTS[to]])


## The menu stays on screen until the other scene comes, so nothing moves behind.
func _enter_game() -> void:
	SaveManager.start_playtime_tracking()
	SceneManager.clear_stack()
	SceneManager.replace_scene(Towns.get_current().scene_path)


func _leave_game(to_desktop: bool) -> void:
	if not SaveManager.auto_save() and not _leaves_unsaved:
		_leaves_unsaved = true
		message_requested.emit("The game could not be saved. Once more to leave without saving.")
		return
	if to_desktop:
		get_tree().quit()
		return
	GameManager.is_game_started = false
	SceneManager.clear_stack()
	SceneManager.replace_scene(_MAIN_MENU)


func _input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo or not is_visible_in_tree() \
			or SceneManager.is_transitioning():
		return
	var step: int = int(key.physical_keycode == KEY_E) - int(key.physical_keycode == KEY_Q)
	if step == 0:
		return
	AudioManager.play_sfx("button_click")
	open(_sections[posmod(_sections.find(section) + step, _sections.size())])
	get_viewport().set_input_as_handled()
