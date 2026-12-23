extends GutTest
## Main menu (scenes/main_menu/main_menu.gd).

const MainMenu = preload("res://scenes/main_menu/main_menu.gd")
const Options = preload("res://scenes/menus/camp/options/options_page.gd")
const _DIR := "user://test_saves_main_menu/"

var _saves_dir: String
var _debug: bool
var _menu: Control


func before_each() -> void:
	_saves_dir = SaveManager.saves_dir
	SaveManager.saves_dir = _DIR
	SaveManager.delete_slot(0)
	_debug = DisplayManager.debug_mode
	DisplayManager.debug_mode = false
	GameManager.party = null


func after_each() -> void:
	SaveManager.delete_slot(0)
	SaveManager.saves_dir = _saves_dir
	DisplayManager.debug_mode = _debug


func test_without_a_save_a_new_game_comes_first() -> void:
	_open()
	assert_eq(_entries(), [MainMenu.Entry.NEW_GAME, MainMenu.Entry.SETTINGS, MainMenu.Entry.QUIT])
	assert_eq(_menu._home.selected_entry(), MainMenu.Entry.NEW_GAME)
	assert_eq(_menu._stage._heroes.size(), 3, "the heroes wait by the fire before any game")


func test_with_a_save_the_last_game_comes_first() -> void:
	_save()
	_open()
	assert_has(_entries(), MainMenu.Entry.LOAD)
	assert_eq(_menu._home.selected_entry(), MainMenu.Entry.CONTINUE)


func test_a_new_game_over_saves_asks_first() -> void:
	_save()
	var party: Party = GameManager.party
	_open()
	_menu._start_new_game()
	assert_true(_menu._new_game_armed)
	_menu._start_new_game()  # double click
	assert_eq(GameManager.party, party, "nothing started yet")
	_menu._home.move_selection(1)
	assert_false(_menu._new_game_armed, "looking elsewhere forgets the question")
	for row in _menu._home._rows:
		if row.entry == MainMenu.Entry.NEW_GAME:
			assert_eq(row.subtitle.text, "")


func test_esc_comes_back_from_the_settings() -> void:
	_open()
	_menu._on_chosen(MainMenu.Entry.SETTINGS)
	assert_true(_menu._options.visible)
	assert_false(_menu._front.visible)
	_tap(KEY_ESCAPE)
	assert_false(_menu._options.visible)
	assert_eq(_menu._home.selected_entry(), MainMenu.Entry.SETTINGS)


func test_a_defeat_can_open_the_saves() -> void:
	_save()
	_open()
	_menu.receive_data({"page": "load"})
	assert_eq(_menu._options.section, Options.Section.LOAD)
	assert_eq(_menu._options._tabs.size(), 4, "nothing to save or to leave from here")


func test_the_editors_are_listed_once_the_settings_show_them() -> void:
	DisplayManager.debug_mode = true
	_open()
	assert_has(_entries(), MainMenu.Entry.TOOLS)
	_menu._on_chosen(MainMenu.Entry.TOOLS)
	assert_eq(_entries().size(), MainMenu._TOOLS.size())
	for tool in MainMenu._TOOLS:
		assert_true(ResourceLoader.exists(tool[1]), tool[1])
	_tap(KEY_ESCAPE)
	assert_eq(_menu._home.selected_entry(), MainMenu.Entry.TOOLS)


func test_the_sound_editor_lists_every_sound() -> void:
	var editor: Control = load("res://scenes/debug/sound_editor.tscn").instantiate()
	add_child_autofree(editor)
	assert_eq(editor._sounds.get_child_count(),
		AudioManager.SFX.size() + AudioManager.MUSIC.size() + 1)


func _open() -> void:
	_menu = load("res://scenes/main_menu/main_menu.tscn").instantiate()
	add_child_autofree(_menu)


func _save() -> void:
	GameManager.new_game()
	SaveManager.save_to_slot(0)


func _entries() -> Array:
	return _menu._home._rows.map(func(row: Object) -> int: return row.entry)


func _tap(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	get_viewport().push_input(event)
