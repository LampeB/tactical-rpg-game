extends GutTest
## Options of the game menu: saves and settings (scenes/menus/camp/options/).

const Menu = preload("res://scenes/menus/game_menu.gd")
const Options = preload("res://scenes/menus/camp/options/options_page.gd")
const SavesPage = preload("res://scenes/menus/camp/options/saves_page.gd")
const SettingsPage = preload("res://scenes/menus/camp/options/settings_page.gd")
const Setting = preload("res://scenes/menus/camp/options/game_setting.gd")
const _DIR := "user://test_saves/"

var _saves_dir: String
var _bindings: Dictionary


func before_each() -> void:
	_saves_dir = SaveManager.saves_dir
	SaveManager.saves_dir = _DIR
	_erase_saves()
	_bindings = InputManager.custom_bindings.duplicate()
	GameManager.new_game()


func after_each() -> void:
	_erase_saves()
	SaveManager.saves_dir = _saves_dir
	for action in InputManager.custom_bindings.keys():
		if not _bindings.has(action):
			InputManager.reset_action(action)
	for action in _bindings:
		InputManager.rebind_action(action, _bindings[action][0])
	get_tree().paused = false


# --- Saves ------------------------------------------------------------------

func test_the_quick_save_is_the_first_choice() -> void:
	var page: Control = _open_saves(true)
	watch_signals(page)
	_tap(KEY_ENTER)
	assert_signal_emitted(page, "saved")
	assert_false(SaveManager.get_auto_save_meta().is_empty())
	assert_eq(SaveManager.get_all_slots_meta(), [{}, {}, {}, {}, {}] as Array[Dictionary])


func test_saves_in_the_chosen_slot() -> void:
	var page: Control = _open_saves(true)
	page._select(3)
	page._act()
	assert_eq(SaveManager.get_slot_meta(2).get("history_count"), 1)
	assert_eq(page._selected, 3, "it stays selected")


func test_loading_opens_on_the_last_game_played() -> void:
	SaveManager.save_to_slot(1)
	var page: Control = _open_saves(false)
	assert_eq(page._selected, 2)
	assert_eq(page._action.text, "Load")


func test_an_empty_slot_cannot_be_loaded_or_erased() -> void:
	SaveManager.save_to_slot(1)
	var page: Control = _open_saves(false)
	watch_signals(page)
	page._select(1)
	assert_false(page._action.visible)
	assert_false(page._erase.visible)
	page._act()
	assert_signal_not_emitted(page, "loaded")


func test_loads_an_earlier_save_of_the_slot() -> void:
	GameManager.gold = 111
	SaveManager.save_to_slot(0)
	GameManager.gold = 222
	SaveManager.save_to_slot(0)
	var page: Control = _open_saves(false)
	page._select(1)
	watch_signals(page)
	_tap(KEY_RIGHT)
	assert_eq(page._version, 1)
	_tap(KEY_ENTER)
	assert_signal_emitted(page, "loaded")
	assert_eq(GameManager.gold, 111)


func test_erasing_asks_first() -> void:
	SaveManager.save_to_slot(0)
	var page: Control = _open_saves(false)
	page._select(1)
	_tap(KEY_DELETE)
	assert_false(SaveManager.get_slot_meta(0).is_empty())
	page._select(2)
	page._select(1)
	_tap(KEY_DELETE)
	assert_false(SaveManager.get_slot_meta(0).is_empty(), "looking elsewhere forgets the question")
	_tap(KEY_DELETE)
	assert_false(SaveManager.get_slot_meta(0).is_empty(), "a double press has not read the question")
	page._armed_at = -page._READING_MSEC
	_tap(KEY_DELETE)
	assert_true(SaveManager.get_slot_meta(0).is_empty())
	assert_eq(page._selected, 1)


func test_the_question_before_erasing_fits_on_the_screen() -> void:
	var scale: float = UIThemes.font_scale
	UIThemes.font_scale = 1.4
	SaveManager.save_to_slot(0)
	SaveManager.save_to_slot(0)
	var page: Control = SavesPage.new()
	add_child_autofree(page)
	page.set_anchors_preset(Control.PRESET_TOP_LEFT)
	page.position = Vector2(Options.SIDE, 194)
	page.size = Vector2(2160 - 2 * Options.SIDE, 945)
	page.open(true)
	page._select(1)
	page._erase_slot()
	await wait_process_frames(2)
	assert_lt(page._erase.get_global_rect().end.x, 2160.0)
	assert_lt(page._erase.get_global_rect().end.y, page._action.global_position.y)
	assert_lt(page._brief.get_global_rect().end.x, 2160.0)
	assert_lt(page._brief.get_global_rect().end.y, page._erase.global_position.y)
	UIThemes.font_scale = scale


func test_the_quick_save_cannot_be_erased() -> void:
	SaveManager.auto_save()
	var page: Control = _open_saves(false)
	_tap(KEY_DELETE)
	page._armed_at = -page._READING_MSEC
	_tap(KEY_DELETE)
	assert_eq(page._selected, 0)
	assert_false(SaveManager.get_auto_save_meta().is_empty())


func test_a_save_tells_when_and_where_it_was_made() -> void:
	SaveManager.save_to_slot(0)
	assert_eq(SaveManager.get_slot_meta(0)["entries"][0]["location"], "The village")
	assert_eq(SavesPage._format_when({"timestamp": "2026-12-03T09:05:00"}), "3 Dec  09:05")
	assert_eq(SavesPage._format_when({}), "Unknown date")
	assert_eq(SavesPage.format_playtime(59.0 * 60.0), "59m")
	assert_eq(SavesPage.format_playtime(3725.0), "1h 02m")


# --- Settings ---------------------------------------------------------------

func test_a_bar_stops_at_its_ends_and_a_word_goes_round() -> void:
	var setting: Setting = _make_setting()
	setting.current = 2
	assert_true(setting.move(1))
	assert_eq(setting.current, 0)
	setting.is_bar = true
	assert_false(setting.move(-1))
	assert_eq(setting.current, 0)
	setting.usable = func() -> bool: return false
	assert_false(setting.move(1))


func test_left_and_right_set_the_volume() -> void:
	var before: float = AudioManager.music_volume
	AudioManager.music_volume = 0.8
	var page: Control = _open_settings(SettingsPage.Section.SOUND)
	_tap(KEY_DOWN)
	_tap(KEY_LEFT)
	assert_almost_eq(AudioManager.music_volume, 0.7, 0.001)
	assert_eq(page._rows[1]._value.text, "70%")
	AudioManager.music_volume = before
	AudioManager.save_audio_settings()


func test_the_general_volume_stops_at_its_top() -> void:
	var before: float = AudioManager.master_volume_db
	AudioManager.master_volume_db = 6.0
	assert_eq(AudioManager.master_volume_db, 0.0)
	AudioManager.master_volume_db = before


func test_every_screen_setting_shows_what_is_set() -> void:
	var page: Control = _open_settings(SettingsPage.Section.SCREEN)
	for row in page._rows:
		assert_between(row.setting.current, 0, row.setting.values.size() - 1, row.setting.name)
		assert_eq(row._value.text, row.setting.values[row.setting.current])


func test_the_lines_are_made_again_for_another_font_size() -> void:
	var before: int = DisplayManager.font_scale
	DisplayManager.set_font_scale(100)
	var page: Control = _open_settings(SettingsPage.Section.SCREEN)
	var index: int = page._rows.find_custom(
		func(row: Control) -> bool: return row.setting.name == "Font Size")
	page._select(index)
	page._rows[index].change(1)
	await get_tree().process_frame
	assert_eq(DisplayManager.font_scale, 120)
	assert_eq(page._selected, index)
	assert_eq(page._rows[index]._value.text, "120%")
	DisplayManager.set_font_scale(before)


func test_a_new_key_is_taken_and_can_be_given_back() -> void:
	var page: Control = _open_settings(SettingsPage.Section.KEYS)
	page._select(_find_row(page, "rotate_item"))
	var first: String = InputManager.get_default_key_name("rotate_item")
	_tap(KEY_ENTER)
	assert_true(page._asking)
	_tap(KEY_P)
	assert_false(page._asking)
	assert_eq(InputManager.get_action_key_name("rotate_item"), "P")
	assert_true(page._reset.visible)
	page._reset.pressed.emit()
	assert_eq(InputManager.get_action_key_name("rotate_item"), first)
	assert_false(page._reset.visible)


func test_esc_keeps_the_key_and_the_page() -> void:
	var menu: CanvasLayer = _open_menu()
	var options: Control = menu._views[Menu.Tab.OPTIONS]
	options.open(Options.Section.KEYS)
	var before: String = InputManager.get_action_key_name("move_up")
	_tap(KEY_ENTER)
	_tap(KEY_ESCAPE)
	assert_eq(InputManager.get_action_key_name("move_up"), before)
	assert_eq(menu._current_tab, Menu.Tab.OPTIONS)
	_tap(KEY_ESCAPE)
	assert_eq(menu._current_tab, Menu.HOME)


func test_a_key_that_opens_a_page_can_be_given_without_opening_it() -> void:
	var menu: CanvasLayer = _open_menu()
	menu._views[Menu.Tab.OPTIONS].open(Options.Section.KEYS)
	watch_signals(menu._views[Menu.Tab.OPTIONS])
	_tap(KEY_ENTER)
	_tap(KEY_K)
	assert_eq(menu._current_tab, Menu.Tab.OPTIONS)
	assert_signal_emitted_with_parameters(menu._views[Menu.Tab.OPTIONS], "message_requested",
		["This key is also used for: Spells"])


func test_every_key_that_opens_a_page_can_be_changed() -> void:
	var page: Control = _open_settings(SettingsPage.Section.KEYS)
	for tab in Menu.TAB_ACTIONS:
		assert_gt(_find_row(page, Menu.TAB_ACTIONS[tab]), -1, Menu.TAB_ACTIONS[tab])


func test_a_key_of_the_menus_is_said_too() -> void:
	var page: Control = _open_settings(SettingsPage.Section.KEYS)
	page._select(_find_row(page, "open_options"))
	watch_signals(page)
	_tap(KEY_ENTER)
	_tap(KEY_Q)
	assert_signal_emitted_with_parameters(page, "message_requested",
		["This key is also used for: the hero or section before"])


# --- The page in the menu ---------------------------------------------------

func test_q_and_e_go_from_one_section_to_the_next() -> void:
	var menu: CanvasLayer = _open_menu()
	var options: Control = menu._views[Menu.Tab.OPTIONS]
	assert_eq(options.section, Options.Section.SAVE)
	_tap(KEY_E)
	assert_eq(options.section, Options.Section.LOAD)
	_tap(KEY_Q)
	_tap(KEY_Q)
	assert_eq(options.section, Options.Section.LEAVE)
	assert_true(options._leave.visible)
	assert_false(options._saves.visible)


func test_leaving_without_a_save_asks_first() -> void:
	var menu: CanvasLayer = _open_menu()
	var options: Control = menu._views[Menu.Tab.OPTIONS]
	options.open(Options.Section.LEAVE)
	watch_signals(options)
	GameManager.is_game_started = false  # nothing can be saved
	options._leave._act()
	assert_signal_emitted(options, "message_requested")
	assert_false(SceneManager.is_transitioning())


func test_loading_opens_the_town_of_the_save() -> void:
	Towns.arrive("tarvil")
	SaveManager.save_to_slot(0)
	Towns.arrive(Towns.FIRST)
	var options: Control = _open_menu()._views[Menu.Tab.OPTIONS]
	options.open(Options.Section.LOAD)
	options._saves._act()
	await _wait_for_scene()
	assert_eq(get_tree().current_scene.scene_file_path, "res://scenes/hub/tarvil.tscn")
	get_tree().current_scene.queue_free()


func test_loading_and_leaving_change_the_scene() -> void:
	SaveManager.save_to_slot(0)
	var menu: CanvasLayer = _open_menu()
	var options: Control = menu._views[Menu.Tab.OPTIONS]
	options.open(Options.Section.LOAD)
	options._saves._act()
	assert_true(get_tree().paused, "nothing moves behind the fade")
	await _wait_for_scene()
	assert_eq(get_tree().current_scene.scene_file_path, "res://scenes/hub/hub.tscn")
	options.open(Options.Section.LEAVE)
	options._leave._act()
	await _wait_for_scene()
	assert_eq(get_tree().current_scene.scene_file_path, "res://scenes/main_menu/main_menu.tscn")
	assert_false(GameManager.is_game_started)
	assert_false(SaveManager.get_auto_save_meta().is_empty(), "saved on the way out")
	get_tree().current_scene.queue_free()


func test_the_game_runs_again_when_another_scene_replaces_the_menu() -> void:
	var menu: CanvasLayer = _open_menu()
	assert_true(get_tree().paused)
	remove_child(menu)
	assert_false(get_tree().paused)
	assert_false(get_viewport().disable_3d)


# ---------------------------------------------------------------------------

func _open_saves(writing: bool) -> Control:
	var page: Control = SavesPage.new()
	add_child_autofree(page)
	page.open(writing)
	return page


func _open_settings(section: SettingsPage.Section) -> Control:
	var page: Control = SettingsPage.new()
	add_child_autofree(page)
	page.show_section(section)
	return page


func _open_menu() -> CanvasLayer:
	var menu: CanvasLayer = load("res://scenes/menus/game_menu.tscn").instantiate()
	add_child_autofree(menu)
	menu.open_tab(Menu.Tab.OPTIONS)
	return menu


func _wait_for_scene() -> void:
	while SceneManager.is_transitioning():
		await get_tree().process_frame


func _make_setting() -> Setting:
	var setting := Setting.new()
	setting.values = ["a", "b", "c"]
	setting.apply = func(_index: int) -> void: pass
	return setting


func _find_row(page: Control, action: String) -> int:
	for i in range(page._rows.size()):
		if page._rows[i].setting.action == action:
			return i
	return -1


func _erase_saves() -> void:
	for slot in range(SaveManager.MAX_SLOTS):
		SaveManager.delete_slot(slot)
	var auto: DirAccess = DirAccess.open(_DIR + "auto/")
	if auto:
		for file in auto.get_files():
			auto.remove(file)


func _tap(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		get_viewport().push_input(event)
