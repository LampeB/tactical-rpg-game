extends GutTest
## Game menu: the stats page inside the inventory, the hero shared by the tabs
## (docs/scene-management-and-ui.md, "Game menu").

const Menu = preload("res://scenes/menus/game_menu.gd")

var _menu: CanvasLayer


func before_each() -> void:
	GameManager.new_game()
	_menu = load("res://scenes/menus/game_menu.tscn").instantiate()
	add_child_autofree(_menu)
	_menu._open()


func after_each() -> void:
	get_tree().paused = false


func test_all_stats_opens_the_stats_as_a_page_of_the_inventory() -> void:
	assert_eq(_menu._current_tab, Menu.Tab.INVENTORY)
	assert_false(_menu._tab_buttons.has(Menu.Tab.STATS), "the stats have no tab button")
	_menu._summary.all_stats_requested.emit()
	assert_eq(_menu._current_tab, Menu.Tab.STATS)
	assert_true(_menu._tab_buttons[Menu.Tab.INVENTORY].button_pressed)
	assert_false(_menu._summary.visible)
	_menu._back_to_inventory.pressed.emit()
	assert_eq(_menu._current_tab, Menu.Tab.INVENTORY)
	assert_true(_menu._summary.visible)


func test_hero_chosen_in_a_tab_is_shown_in_the_next_one() -> void:
	var other: String = GameManager.party.squad[1]
	_menu.open_tab(Menu.Tab.SKILLS)
	_menu._select_character(other)
	_menu.open_tab(Menu.Tab.INVENTORY)
	assert_eq(_menu._views[Menu.Tab.INVENTORY]._current_character_id, other)
	assert_eq(_menu._summary._character_id, other)


func test_reopening_follows_the_squad() -> void:
	var first: String = GameManager.party.squad[0]
	_menu._close()
	GameManager.party.squad.erase(first)
	_menu._open()
	assert_eq(_menu._current_character_id, GameManager.party.squad[0])
	assert_eq(_menu._carousel._cards.size(), GameManager.party.squad.size())


func test_tab_already_open_stays_lit() -> void:
	_menu._tab_buttons[Menu.Tab.INVENTORY].set_pressed_no_signal(false)
	_menu.open_tab(Menu.Tab.INVENTORY)
	assert_true(_menu._tab_buttons[Menu.Tab.INVENTORY].button_pressed)
