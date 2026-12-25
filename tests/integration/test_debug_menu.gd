extends GutTest
## F1: when the debug window opens, what it gives, and what it leaves alone.

const _GameMenuScene := preload("res://scenes/menus/game_menu.tscn")

var _debug_before: bool
var _menu: CanvasLayer


func before_each() -> void:
	GameManager.new_game()
	while TutorialManager.is_showing():
		TutorialManager._dismiss()
	_debug_before = DisplayManager.debug_mode
	DisplayManager.debug_mode = true  # not set_debug_mode(): it writes the settings
	_menu = null


func after_each() -> void:
	DebugMenu.close()
	DebugMenu._is_fighting = false
	DisplayManager.debug_mode = _debug_before
	GameManager.is_game_started = true
	if is_instance_valid(_menu):
		_menu.free()
	get_tree().paused = false


func _press(key: Key, pressed: bool = true) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	get_tree().root.push_input(event)


func _tap(key: Key) -> void:
	_press(key)
	_press(key, false)


func _find(text: String) -> void:
	DebugMenu._window._find.text = text
	DebugMenu._window._refresh_list()


func test_f1_opens_and_closes() -> void:
	_tap(KEY_F1)
	assert_true(DebugMenu.is_open())
	assert_true(get_tree().paused)
	_tap(KEY_F1)
	assert_false(DebugMenu.is_open())
	assert_false(get_tree().paused)


func test_f1_does_nothing_without_developer_tools() -> void:
	DisplayManager.debug_mode = false
	_tap(KEY_F1)
	assert_false(DebugMenu.is_open())


func test_f1_does_nothing_before_a_game_starts() -> void:
	GameManager.is_game_started = false
	_tap(KEY_F1)
	assert_false(DebugMenu.is_open())


func test_f1_waits_for_the_end_of_a_fight() -> void:
	DebugMenu._on_combat_started(null)
	_tap(KEY_F1)
	assert_false(DebugMenu.is_open())
	EventBus.combat_ended.emit(false, [])
	assert_true(DebugMenu.can_open())


func test_the_keys_do_not_reach_the_menu_under_it() -> void:
	_menu = _GameMenuScene.instantiate()
	add_child(_menu)
	_menu.toggle()
	_menu.open_tab(_menu.Tab.QUESTS)
	_tap(KEY_F1)
	assert_true(DebugMenu.is_open())
	_tap(KEY_ESCAPE)
	assert_false(DebugMenu.is_open())
	assert_eq(_menu._current_tab, _menu.Tab.QUESTS)
	assert_true(get_tree().paused, "the menu still pauses the game")


func test_gold_is_added_and_taken_back() -> void:
	DebugMenu.open()
	var line: Node = DebugMenu._window._gold.get_parent()
	var before: int = GameManager.gold
	line.get_child(3).pressed.emit()
	assert_eq(GameManager.gold, before + 1000)
	assert_eq(DebugMenu._window._gold.text, "%d gold" % (before + 1000))
	line.get_child(5).pressed.emit()
	assert_eq(GameManager.gold, 0)


func test_a_rune_for_the_bags_is_one_click_away() -> void:
	DebugMenu.open()
	var before: int = GameManager.party.count_runes()
	watch_signals(EventBus)
	DebugMenu._window._rune.pressed.emit()
	assert_eq(GameManager.party.count_runes(), before + 1)
	assert_signal_emitted(EventBus, "stash_changed")
	assert_string_contains(DebugMenu._window._result.text, "Spatial Rune")


func test_enter_gives_the_chosen_item_to_the_stash() -> void:
	DebugMenu.open()
	_find("gem")
	var item: ItemData = DebugMenu._window._get_chosen()
	var before: int = GameManager.party.stash.count(item)
	DebugMenu._window._counts.choose(5)
	watch_signals(EventBus)
	_tap(KEY_ENTER)
	assert_eq(GameManager.party.stash.count(item), before + 5)
	assert_signal_emitted(EventBus, "stash_changed")


func test_the_arrows_choose_in_the_list() -> void:
	DebugMenu.open()
	_find("sword")
	var window: Window = DebugMenu._window
	_tap(KEY_DOWN)
	assert_eq(window._get_chosen(), window._items[1])
	_tap(KEY_UP)
	_tap(KEY_UP)
	assert_eq(window._get_chosen(), window._items[-1])


func test_nothing_found_gives_nothing() -> void:
	DebugMenu.open()
	_find("no such thing")
	var before: int = GameManager.party.stash.size()
	_tap(KEY_DOWN)
	_tap(KEY_ENTER)
	assert_eq(GameManager.party.stash.size(), before)


func test_a_hero_of_the_party_can_take_the_item() -> void:
	DebugMenu.open()
	var hero: String = GameManager.party.roster.keys()[0]
	GameManager.party.grid_inventories[hero].clear()
	_find("potion")
	DebugMenu._window._counts.choose(1)
	DebugMenu._window._takers.choose(hero)
	_tap(KEY_ENTER)
	assert_eq(GameManager.party.grid_inventories[hero].get_all_placed_items().size(), 1)
