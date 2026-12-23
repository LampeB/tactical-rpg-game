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
	assert_eq(_menu._views[Menu.Tab.INVENTORY]._current_character_id, GameManager.party.squad[0])
	assert_eq(_menu._carousel._cards.size(), GameManager.party.squad.size())


func test_tab_already_open_stays_lit() -> void:
	_menu._tab_buttons[Menu.Tab.INVENTORY].set_pressed_no_signal(false)
	_menu.open_tab(Menu.Tab.INVENTORY)
	assert_true(_menu._tab_buttons[Menu.Tab.INVENTORY].button_pressed)


func test_passives_tab_is_not_left_lit() -> void:
	# Hold the push to the passive tree: only the menu is under test.
	SceneManager._is_transitioning = true
	_menu._tab_buttons[Menu.Tab.PASSIVES].button_pressed = true
	_menu._tab_buttons[Menu.Tab.PASSIVES].pressed.emit()
	SceneManager._pending_request = {}
	SceneManager._is_transitioning = false
	assert_false(_menu.is_open())
	_menu._open()
	assert_false(_menu._tab_buttons[Menu.Tab.PASSIVES].button_pressed)
	assert_true(_menu._tab_buttons[Menu.Tab.INVENTORY].button_pressed)


func test_stat_passives_count_in_the_summary_and_the_full_stats() -> void:
	var hero_id: String = _menu._current_character_id
	var node: PassiveNodeData = _first_node_with(Enums.Stat.PHYSICAL_ATTACK)
	GameManager.party.unlock_passive(hero_id, node.id)
	_menu._close()
	_menu._open()
	var entity: CombatEntity = CombatEntity.from_character(GameManager.party.roster[hero_id],
		GameManager.party.grid_inventories[hero_id],
		GameManager.party.get_passive_bonuses(hero_id, PassiveTreeDatabase.get_passive_tree()))
	var total: String = str(int(entity.get_effective_stat(Enums.Stat.PHYSICAL_ATTACK)))
	assert_has(_texts_in(_menu._summary), total)
	_menu.open_tab(Menu.Tab.STATS)
	assert_has(_texts_in(_menu._views[Menu.Tab.STATS]), total)


func _first_node_with(stat: Enums.Stat) -> PassiveNodeData:
	for node in PassiveTreeDatabase.get_passive_tree().nodes:
		for modifier in node.stat_modifiers:
			if modifier.stat == stat:
				return node
	return null


func _texts_in(root: Node) -> Array[String]:
	var texts: Array[String] = []
	for label in root.find_children("*", "Label", true, false):
		if not label.is_queued_for_deletion():
			texts.append(label.text)
	return texts


func test_item_details_come_back_after_a_tab_shortcut() -> void:
	var tooltip: PanelContainer = _menu._views[Menu.Tab.INVENTORY]._item_tooltip
	var header: Control = tooltip.get_node("Scroll/Margin/VBox/Header")
	var item: ItemData = ItemDatabase.get_item("sword_common")
	tooltip.show_for_item(item)
	assert_true(header.visible)
	_menu._open()  # what a tab key does before it opens its tab
	assert_false(header.visible)
	tooltip.show_for_item(item)
	assert_true(header.visible)


func test_summary_follows_an_item_put_back_in_the_stash() -> void:
	var panel: Control = _menu._views[Menu.Tab.INVENTORY]
	var hero_id: String = _menu._current_character_id
	var inventory: GridInventory = GameManager.party.grid_inventories[hero_id]
	var attack: String = str(int(CombatEntity.from_character(GameManager.party.roster[hero_id],
		inventory).get_effective_stat(Enums.Stat.PHYSICAL_ATTACK)))
	assert_has(_texts_in(_menu._summary), attack)
	for placed in inventory.get_all_placed_items().duplicate():
		panel._start_drag_from_grid(placed)
		panel._return_to_stash()
	await get_tree().process_frame  # the old rows are freed
	var base: int = GameManager.party.roster[hero_id].get_base_stat(Enums.Stat.PHYSICAL_ATTACK)
	assert_ne(str(base), attack, "the starting gear gives attack")
	assert_has(_texts_in(_menu._summary), str(base))
	assert_does_not_have(_texts_in(_menu._summary), attack)


func test_hero_card_follows_hp_gear_put_back_in_the_stash() -> void:
	var hero_id: String = _menu._current_character_id
	var party: Party = GameManager.party
	var inventory: GridInventory = party.grid_inventories[hero_id]
	for placed in inventory.get_all_placed_items().duplicate():
		inventory.remove_item(placed)
	var amulet: ItemData = ItemDatabase.get_item("gold_medallion_uncommon").duplicate()
	var bonus := StatModifier.new()
	bonus.value = 30.0
	amulet.stat_modifiers = [bonus] as Array[StatModifier]
	var worn: GridInventory.PlacedItem = null
	for cell in inventory.grid_template.get_active_cells():
		if worn == null:
			worn = inventory.place_item(amulet, cell, 0)
	assert_not_null(worn)
	party.character_vitals[hero_id]["current_hp"] = party.get_max_hp(hero_id)
	EventBus.inventory_changed.emit(hero_id)
	var card: PartyCard = _menu._carousel._cards[hero_id]
	var worn_hp: int = int(card._hp_value.text)
	var panel: Control = _menu._views[Menu.Tab.INVENTORY]
	panel._start_drag_from_grid(worn)
	panel._return_to_stash()
	assert_eq(int(card._hp_value.text), worn_hp - 30)
	assert_eq(int(card._hp_value.text), party.get_current_hp(hero_id))
