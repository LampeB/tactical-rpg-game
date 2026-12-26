extends GutTest
## Passives page of the game menu (docs/passive-skill-tree.md).

const Menu = preload("res://scenes/menus/game_menu.gd")
const _Glyphs = preload("res://scenes/menus/camp/passives/passive_glyphs.gd")

var _menu: CanvasLayer
var _page: Control
var _hero: String


func before_each() -> void:
	_close_tutorials()
	GameManager.new_game()
	GameManager.set_flag("tutorial_first_skill_tree", true)
	GameManager.gold = 1000
	_menu = load("res://scenes/menus/game_menu.tscn").instantiate()
	add_child_autofree(_menu)
	_menu.open_tab(Menu.Tab.PASSIVES)
	_page = _menu._views[Menu.Tab.PASSIVES]
	_hero = GameManager.party.squad[0]


func after_each() -> void:
	_menu._close()
	_close_tutorials()
	get_tree().paused = false


func test_opens_on_a_passive_that_can_be_learnt() -> void:
	assert_true(_page._selected in _page._open_passives())
	assert_eq(_page._price.text, "%d gold" % Constants.get_passive_cost(0))
	assert_false(_page._action.disabled)


func test_learning_a_far_passive_buys_the_whole_way() -> void:
	_page._select("w_bulwark")
	var route: Array[String] = _page._route_to("w_bulwark")
	assert_gt(route.size(), 1)
	_page._action.pressed.emit()
	assert_eq(GameManager.party.get_unlocked_passives(_hero), route)
	assert_eq(GameManager.gold, 1000 - PassiveRoute.price(0, route.size()))
	assert_false(_page._action.visible, "nothing left to learn there")
	assert_eq(_page._summary.text, "%d learnt of %d" % [route.size(), _page._tree.nodes.size()])


func test_every_passive_learnt_is_announced() -> void:
	watch_signals(EventBus)
	_page._on_double_picked("w_fortitude")
	assert_signal_emit_count(EventBus, "passive_unlocked", 2)


func test_without_the_gold_nothing_is_learnt() -> void:
	GameManager.gold = 60
	_page._select("w_fortitude")  # 50 + 60
	assert_true(_page._action.disabled)
	assert_eq(_page._price.text, "110 gold, 50 missing")
	_page._learn()
	assert_eq(GameManager.party.get_unlocked_passives(_hero), [])
	assert_eq(GameManager.gold, 60)


func test_the_plate_shows_what_the_way_changes_then_what_was_won() -> void:
	var before: int = _menu._plate.get_shown_stats()[Enums.Stat.PHYSICAL_ATTACK]
	_page._select("w_might")
	assert_eq(_menu._plate._changes[Enums.Stat.PHYSICAL_ATTACK].text, "+3")
	_page._learn()
	assert_eq(_menu._plate._changes[Enums.Stat.PHYSICAL_ATTACK].text, "")
	assert_eq(_menu._plate.get_shown_stats()[Enums.Stat.PHYSICAL_ATTACK], before + 3)


func test_the_preview_goes_with_the_page() -> void:
	_page._select("w_might")
	_menu.open_tab(Menu.Tab.STATS)
	assert_eq(_menu._plate._changes[Enums.Stat.PHYSICAL_ATTACK].text, "")


func test_the_preview_goes_with_the_page_under_the_cursor() -> void:
	_page._select("w_might")
	_page._map._point("w_bulwark")
	_menu.open_tab(Menu.Tab.STATS)
	_page._map._point("")  # the engine tells the hidden map that the cursor left
	assert_eq(_menu._plate._changes[Enums.Stat.PHYSICAL_ATTACK].text, "")


func test_enter_learns_the_passive_shown() -> void:
	_page._select("w_vigor")
	_page._map._point("w_tough")
	_press(KEY_ENTER)
	assert_eq(GameManager.party.get_unlocked_passives(_hero), ["w_tough"])
	assert_eq(_page._selected, "w_tough")


func test_arrows_win_over_a_cursor_at_rest() -> void:
	_page._map._point("w_vigor")
	_press(KEY_RIGHT)
	var shown: String = _page._selected
	assert_ne(shown, "w_vigor")
	_press(KEY_ENTER)
	assert_eq(GameManager.party.get_unlocked_passives(_hero).back(), shown)


func test_the_previous_hero_key_works_on_azerty() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_A
	event.physical_keycode = KEY_Q
	event.pressed = true
	get_viewport().push_input(event, true)
	assert_eq(_page._character_id, GameManager.party.squad.back())


func test_the_first_passive_shown_is_previewed_too() -> void:
	GameManager.party.unlock_passive("rogue", "w_tough")
	_menu._select_character("rogue")
	assert_eq(_page._selected, "w_might", "next to what the hero knows")  # +3 physical attack
	assert_eq(_menu._plate._changes[Enums.Stat.PHYSICAL_ATTACK].text, "+3")


func test_every_hero_starts_from_the_same_entrances() -> void:
	for id in GameManager.party.squad:
		_menu._select_character(id)
		assert_eq(_page._open_passives(), _page._tree.starting_nodes, id)


func test_what_a_hero_learns_is_theirs_alone() -> void:
	_page._select("m_focus")  # the warrior, by an entrance that was the mage's
	_page._learn()
	assert_eq(GameManager.party.get_unlocked_passives(_hero), ["m_focus"])
	_menu._select_character("mage")
	assert_eq(GameManager.party.get_unlocked_passives("mage"), [])
	assert_true("m_focus" in _page._open_passives())
	assert_eq(_page._price.text, "%d gold" % Constants.get_passive_cost(0))


func test_the_cursor_shows_a_passive_and_leaves_the_chosen_one() -> void:
	_page._select("w_vigor")
	_page._map._point("w_bulwark")
	assert_gt(_page._map._route.size(), 1)
	assert_eq(_page._selected, "w_vigor")
	_page._map._point("")
	assert_eq(_page._map._route, ["w_vigor"])


func test_the_map_finds_the_passive_under_the_cursor() -> void:
	await get_tree().process_frame
	for node in _page._tree.nodes:
		var at: Vector2 = _page._map.place_of(node.id)
		assert_eq(_page._map.id_at(at), node.id)
		assert_true(Rect2(Vector2.ZERO, _page._map.size).has_point(at), "%s is on the map" % node.id)


func test_a_real_click_chooses_and_a_double_click_learns() -> void:
	await get_tree().process_frame
	_click("w_tough", true)  # the end of a double click on the camp
	assert_eq(_page._selected, "w_tough")
	assert_eq(GameManager.party.get_unlocked_passives(_hero), [])
	_click("w_tough", true)
	assert_eq(GameManager.party.get_unlocked_passives(_hero), ["w_tough"])


func test_arrows_reach_every_passive() -> void:
	var reached: Array[String] = ["w_vigor"]
	for id in reached:
		for direction in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var next: String = _page._map.neighbour_towards(id, direction)
			if not next in reached:
				reached.append(next)
	assert_eq(reached.size(), _page._tree.nodes.size())


func test_arrow_and_enter_keys() -> void:
	_page._select("w_vigor")
	_press(KEY_RIGHT)
	assert_ne(_page._selected, "w_vigor")
	var chosen: String = _page._selected
	_press(KEY_ENTER)
	assert_true(GameManager.party.is_passive_unlocked(_hero, chosen))


func test_every_passive_has_a_sign_of_its_kind() -> void:
	for node in _page._tree.nodes:
		assert_true(_Glyphs.has_own(node), "%s has a sign" % node.id)


func test_the_first_visit_explains_the_page() -> void:
	_menu._close()
	GameManager.story_flags.erase("tutorial_first_skill_tree")
	_menu.open_tab(Menu.Tab.PASSIVES)
	assert_true(TutorialManager.is_showing())


func _click(id: String, double: bool) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.double_click = double
	click.position = _page._map.global_position + _page._map.place_of(id)
	click.global_position = click.position
	get_viewport().push_input(click, true)


func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	_page._input(event)


func _close_tutorials() -> void:
	while TutorialManager.is_showing():
		TutorialManager._dismiss()
