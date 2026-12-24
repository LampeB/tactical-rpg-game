extends GutTest
## Game menu: the camp, its pages and the inventory page
## (docs/scene-management-and-ui.md, "Game menu").

const Menu = preload("res://scenes/menus/game_menu.gd")

var _menu: CanvasLayer


func before_each() -> void:
	_close_tutorials()  # one may be left by the test of another scene
	GameManager.new_game()
	for id in ["first_inventory", "first_skill_tree"]:
		GameManager.set_flag("tutorial_" + id, true)
	_menu = load("res://scenes/menus/game_menu.tscn").instantiate()
	add_child_autofree(_menu)
	_menu._open()


func after_each() -> void:
	_menu._close()
	_close_tutorials()
	get_tree().paused = false


# --- The camp and its pages -------------------------------------------------

func test_opens_on_the_camp_with_the_squad_around_the_fire() -> void:
	assert_eq(_menu._current_tab, Menu.HOME)
	assert_true(_menu._home.visible)
	assert_false(_menu._page.visible)
	for id in GameManager.party.squad:
		assert_true(_menu._stage._heroes.has(id), "%s is at the camp" % id)


func test_an_entry_opens_its_page_and_esc_comes_back() -> void:
	_menu._home.confirm()
	assert_eq(_menu._current_tab, Menu.Tab.INVENTORY)
	assert_false(_menu._home.visible)
	_tap(KEY_ESCAPE)
	assert_eq(_menu._current_tab, Menu.HOME)
	assert_true(_menu.is_open())
	_tap(KEY_ESCAPE)
	assert_false(_menu.is_open())


func test_the_camp_comes_back_on_the_page_just_left() -> void:
	_menu.open_tab(Menu.Tab.QUESTS)
	_menu._go_back()
	assert_eq(_menu._home.selected_entry(), Menu.Tab.QUESTS)


func test_only_the_selected_entry_keeps_its_subtitle() -> void:
	for i in range(4):
		_menu._home.move_selection(1)
		await get_tree().create_timer(0.03).timeout
	await get_tree().create_timer(0.4).timeout
	for i in range(_menu._home._rows.size()):
		assert_almost_eq(_menu._home._rows[i].subtitle.modulate.a,
			0.95 if i == _menu._home._selected else 0.0, 0.01)


func test_every_page_opens_and_leaves_the_others_hidden() -> void:
	for tab in [Menu.Tab.INVENTORY, Menu.Tab.SPELLS, Menu.Tab.PASSIVES, Menu.Tab.STATS,
			Menu.Tab.QUESTS, Menu.Tab.GLOSSARY, Menu.Tab.OPTIONS]:
		_menu.open_tab(tab)
		for other in _menu._views:
			assert_eq(_menu._views[other].visible, other == tab)


func test_a_page_already_built_does_not_take_esc_from_the_next_one() -> void:
	_menu.open_tab(Menu.Tab.QUESTS)
	_menu.open_tab(Menu.Tab.SPELLS)
	_tap(KEY_ESCAPE)
	assert_eq(_menu._current_tab, Menu.HOME)


func test_all_stats_is_a_page_of_the_inventory() -> void:
	_menu.open_tab(Menu.Tab.INVENTORY)
	_menu._plate.all_stats_requested.emit()
	assert_eq(_menu._current_tab, Menu.Tab.STATS)
	_menu._go_back()
	assert_eq(_menu._current_tab, Menu.Tab.INVENTORY)


func test_page_key_opens_its_page_and_closes_the_menu_again() -> void:
	_menu._close()
	_menu._use_shortcut(Menu.Tab.INVENTORY)
	assert_eq(_menu._current_tab, Menu.Tab.INVENTORY)
	_menu._use_shortcut(Menu.Tab.INVENTORY)
	assert_false(_menu.is_open())


func test_only_the_new_page_shows_after_closing_on_another_one() -> void:
	_menu.open_tab(Menu.Tab.OPTIONS)
	_menu._close()
	_menu._use_shortcut(Menu.Tab.INVENTORY)
	_menu._use_shortcut(Menu.Tab.INVENTORY)
	_menu._use_shortcut(Menu.Tab.SPELLS)
	for tab in _menu._views:
		assert_eq(_menu._views[tab].visible, tab == Menu.Tab.SPELLS)


func test_passives_is_a_page_about_the_hero_of_the_menu() -> void:
	_menu._select_character(GameManager.party.squad[1])
	_menu.open_tab(Menu.Tab.PASSIVES)
	assert_true(_menu.is_open())
	assert_eq(_menu._views[Menu.Tab.PASSIVES]._character_id, GameManager.party.squad[1])
	_tap(KEY_E)
	assert_eq(_menu._views[Menu.Tab.PASSIVES]._character_id, GameManager.party.squad[2])


func test_page_key_is_refused_when_the_scene_says_so() -> void:
	_menu._close()
	_menu.can_open = func() -> bool: return false
	_menu._use_shortcut(Menu.Tab.INVENTORY)
	assert_false(_menu.is_open())


func test_the_world_is_drawn_again_once_closed() -> void:
	assert_true(get_viewport().disable_3d)
	_menu._close()
	assert_false(get_viewport().disable_3d)


func test_first_visit_explains_the_inventory_and_leaves_the_game_paused() -> void:
	GameManager.story_flags.erase("tutorial_first_inventory")
	_menu.open_tab(Menu.Tab.INVENTORY)
	assert_true(TutorialManager.is_showing())
	_tap(KEY_ESCAPE)
	assert_false(TutorialManager.is_showing())
	assert_eq(_menu._current_tab, Menu.Tab.INVENTORY, "that Esc only closed the tooltip")
	assert_true(get_tree().paused)


# --- Heroes -----------------------------------------------------------------

func test_hero_chosen_on_a_page_is_shown_on_the_next_one() -> void:
	var other: String = GameManager.party.squad[1]
	_menu.open_tab(Menu.Tab.SPELLS)
	_tap(KEY_E)
	assert_eq(_menu._current_character_id, other)
	_menu.open_tab(Menu.Tab.INVENTORY)
	assert_eq(_menu._views[Menu.Tab.INVENTORY]._current_character_id, other)
	assert_eq(_menu._plate._character_id, other)


func test_q_goes_around_the_squad() -> void:
	_menu.open_tab(Menu.Tab.INVENTORY)
	_tap(KEY_Q)
	assert_eq(_menu._current_character_id, GameManager.party.squad.back())


func test_reopening_follows_the_squad() -> void:
	var first: String = GameManager.party.squad[0]
	_menu._close()
	GameManager.party.squad.erase(first)
	_menu.open_tab(Menu.Tab.INVENTORY)
	assert_eq(_menu._current_character_id, GameManager.party.squad[0])
	assert_eq(_menu._views[Menu.Tab.INVENTORY]._current_character_id, GameManager.party.squad[0])
	assert_false(_menu._stage._heroes.has(first))


func test_stat_passives_count_in_the_summary_and_the_full_stats() -> void:
	var hero_id: String = _menu._current_character_id
	var node: PassiveNodeData = _first_node_with(Enums.Stat.PHYSICAL_ATTACK)
	GameManager.party.unlock_passive(hero_id, node.id)
	_menu._close()
	_menu.open_tab(Menu.Tab.INVENTORY)
	var entity: CombatEntity = CombatEntity.from_character(GameManager.party.roster[hero_id],
		GameManager.party.grid_inventories[hero_id],
		GameManager.party.get_passive_bonuses(hero_id, PassiveTreeDatabase.get_passive_tree()))
	var total: String = str(int(entity.get_effective_stat(Enums.Stat.PHYSICAL_ATTACK)))
	assert_has(_texts_in(_menu._plate), total)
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


# --- Inventory page ---------------------------------------------------------

func test_item_details_come_back_after_a_page_change() -> void:
	var tooltip: PanelContainer = _inventory_page()._item_tooltip
	var header: Control = tooltip.get_node("Scroll/Margin/VBox/Header")
	var item: ItemData = ItemDatabase.get_item("sword_common")
	tooltip.show_for_item(item)
	assert_true(header.visible)
	_menu.open_tab(Menu.Tab.SPELLS)
	_menu.open_tab(Menu.Tab.INVENTORY)
	assert_false(header.visible)
	tooltip.show_for_item(item)
	assert_true(header.visible)


func test_plate_follows_an_item_put_back_in_the_stash() -> void:
	var panel: Control = _inventory_page()
	var worn: int = _shown(Enums.Stat.PHYSICAL_ATTACK)
	for placed in _backpack().get_all_placed_items().duplicate():
		panel._start_drag_from_grid(placed)
		panel._return_to_stash()
	var base: int = _hero().get_base_stat(Enums.Stat.PHYSICAL_ATTACK)
	assert_ne(base, worn, "the starting gear gives attack")
	assert_eq(_shown(Enums.Stat.PHYSICAL_ATTACK), base)


func test_plate_follows_the_hp_of_gear_put_back_in_the_stash() -> void:
	var panel: Control = _inventory_page()
	var worn: GridInventory.PlacedItem = _wear_hp_amulet(30.0)
	var party: Party = GameManager.party
	var hero_id: String = _menu._current_character_id
	party.character_vitals[hero_id]["current_hp"] = party.get_max_hp(hero_id)
	EventBus.inventory_changed.emit(hero_id)
	var before: int = party.get_current_hp(hero_id)
	panel._start_drag_from_grid(worn)
	panel._return_to_stash()
	assert_eq(party.get_current_hp(hero_id), before - 30)
	assert_has(_texts_in(_menu._plate), "HP %d / %d" % [before - 30, before - 30])


func test_a_click_elsewhere_leaves_the_search_field() -> void:
	var stash: PanelContainer = _inventory_page()._stash_panel
	stash.focus_search()
	assert_true(stash._find.has_focus())
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = stash._find.get_global_rect().position - Vector2(50, 50)
	stash._input(click)
	assert_false(stash._find.has_focus())


func test_double_click_equips_and_puts_back() -> void:
	var panel: Control = _inventory_page()
	var party: Party = GameManager.party
	var count: int = _backpack().get_all_placed_items().size()
	var index: int = _stash_index_of_a_fitting_item()
	var item: ItemData = party.stash[index]
	panel._on_stash_item_double_clicked(item, index)
	var placed: GridInventory.PlacedItem = _backpack().get_all_placed_items().back()
	assert_eq(placed.item_data, item)
	assert_does_not_have(party.stash, item)
	panel._on_grid_cell_double_clicked(placed.get_occupied_cells()[0])
	assert_eq(_backpack().get_all_placed_items().size(), count)
	assert_has(party.stash, item)


func test_item_in_hand_goes_back_when_the_menu_closes() -> void:
	var panel: Control = _inventory_page()
	var item: ItemData = GameManager.party.stash[2]
	panel._start_drag_from_stash(item, 2)
	_menu._close()
	assert_false(panel._drag.is_dragging())
	assert_eq(GameManager.party.stash[2], item)


func test_esc_puts_down_the_item_in_hand_before_leaving() -> void:
	var panel: Control = _inventory_page()
	panel._start_drag_from_stash(GameManager.party.stash[0], 0)
	_tap(KEY_ESCAPE)
	assert_false(panel._drag.is_dragging())
	assert_eq(_menu._current_tab, Menu.Tab.INVENTORY)


func test_stats_preview_leaves_the_backpack_alone() -> void:
	var panel: Control = _inventory_page()
	var before: Array = _backpack().get_all_placed_items().duplicate()
	var index: int = _stash_index_of_a_fitting_item()
	var place: Dictionary = ItemPlacer.find_best(_backpack(), GameManager.party.stash[index])
	watch_signals(panel)
	panel._start_drag_from_stash(GameManager.party.stash[index], index)
	panel._drag.rotation = place["rotation"]
	panel._preview_at(_backpack(), place["pos"])
	assert_signal_emitted(panel, "stats_previewed")
	assert_eq(_backpack().get_all_placed_items(), before)


func test_double_click_never_merges_two_items() -> void:
	var panel: Control = _inventory_page()
	for placed in _backpack().get_all_placed_items().duplicate():
		_backpack().remove_item(placed)
	var gem: ItemData = ItemDatabase.get_item("fire_gem_common")
	_backpack().place_item(gem, Vector2i(10, 11), 0)
	var dagger: ItemData = ItemDatabase.get_item("dagger_lshaped_common")
	GameManager.party.stash.append_array([dagger, dagger])
	for i in range(2):
		panel._on_stash_item_double_clicked(dagger, GameManager.party.stash.size() - 1)
	var worn: int = _backpack().get_all_placed_items().filter(
		func(placed: GridInventory.PlacedItem) -> bool: return placed.item_data == dagger).size()
	assert_eq(worn, 2)


func test_discard_from_the_backpack_keeps_the_same_item_of_the_stash() -> void:
	var panel: Control = _inventory_page()
	var worn: GridInventory.PlacedItem = _backpack().get_all_placed_items()[0]
	var item: ItemData = worn.item_data
	GameManager.party.stash.append(item)
	var stash: int = GameManager.party.stash.size()
	var count: int = _backpack().get_all_placed_items().size()
	panel._start_drag_from_grid(worn)
	panel._ask_to_discard_dragged()
	panel._on_discard_confirmed()
	assert_eq(GameManager.party.stash.size(), stash)
	assert_eq(_backpack().get_all_placed_items().size(), count - 1)


func test_discard_from_the_stash_keeps_the_same_item_of_the_backpack() -> void:
	var panel: Control = _inventory_page()
	var item: ItemData = _backpack().get_all_placed_items()[0].item_data
	GameManager.party.stash.append(item)
	var stash: int = GameManager.party.stash.size()
	var count: int = _backpack().get_all_placed_items().size()
	panel._start_drag_from_stash(item, stash - 1)
	panel._ask_to_discard_dragged()
	panel._on_discard_confirmed()
	assert_eq(GameManager.party.stash.size(), stash - 1)
	assert_eq(_backpack().get_all_placed_items().size(), count)


func test_weapon_without_its_hand_is_never_lost() -> void:
	var panel: Control = _inventory_page()
	for placed in _backpack().get_all_placed_items().duplicate():
		_backpack().remove_item(placed)
	_backpack().commands_plants = true
	var arm: GridInventory.PlacedItem = _wear(ItemDatabase.get_item("plant_arm_common"))
	var dagger: ItemData = ItemDatabase.get_item("dagger_lshaped_common")
	var first: GridInventory.PlacedItem = _wear(dagger)
	_wear(dagger)
	_wear(dagger)
	_wear(ItemDatabase.get_item("gold_medallion_uncommon"))
	panel._on_grid_cell_double_clicked(arm.get_occupied_cells()[0])
	assert_eq(_backpack().get_all_placed_items().size(), 4)
	panel._start_drag_from_grid(first)
	panel._cancel_drag()
	assert_eq(_backpack().get_all_placed_items().size(), 4, "put back although it needs a third hand")
	panel._start_drag_from_grid(first)
	panel._ask_to_discard_dragged()
	panel._on_discard_confirmed()
	assert_eq(_backpack().get_all_placed_items().size(), 3)
	assert_does_not_have(_backpack().get_all_placed_items(), first)


func test_moving_an_arm_announces_no_loss() -> void:
	var panel: Control = _inventory_page()
	for placed in _backpack().get_all_placed_items().duplicate():
		_backpack().remove_item(placed)
	_backpack().commands_plants = true
	var arm: GridInventory.PlacedItem = _wear(ItemDatabase.get_item("plant_arm_common"))
	for i in range(3):
		_wear(ItemDatabase.get_item("dagger_lshaped_common"))
	EventBus.inventory_changed.emit(_menu._current_character_id)
	var worn: int = _shown(Enums.Stat.PHYSICAL_ATTACK)
	panel._start_drag_from_grid(arm)
	var trial: CombatEntity = panel._entity_with(_backpack(), arm.grid_position)
	assert_eq(int(trial.get_effective_stat(Enums.Stat.PHYSICAL_ATTACK)), worn)
	panel._cancel_drag()


func test_preview_of_a_weapon_in_the_third_hand() -> void:
	var panel: Control = _inventory_page()
	for placed in _backpack().get_all_placed_items().duplicate():
		_backpack().remove_item(placed)
	_backpack().commands_plants = true
	_wear(ItemDatabase.get_item("plant_arm_common"))
	var dagger: ItemData = ItemDatabase.get_item("dagger_lshaped_common")
	_wear(dagger)
	_wear(dagger)
	panel._start_drag_from_stash(dagger, 0)
	var at: Dictionary = ItemPlacer.find_best(_backpack(), dagger)
	panel._drag.rotation = at["rotation"]
	assert_not_null(panel._entity_with(_backpack(), at["pos"]))
	panel._cancel_drag()


func test_slots_show_what_is_taken_and_what_is_free() -> void:
	var panel: Control = _inventory_page()
	for placed in _backpack().get_all_placed_items().duplicate():
		_backpack().remove_item(placed)
	EventBus.inventory_changed.emit(_menu._current_character_id)
	assert_has(_texts_in(panel._hero_slots), "Hands 0 / 2")
	assert_has(_texts_in(panel._hero_slots), "Rings 0 / 10")
	assert_eq(_taken_slots(panel).size(), 0)
	_wear(ItemDatabase.get_item("sword_common"))
	_wear(ItemDatabase.get_item("cloth_gloves_common"))
	_wear(ItemDatabase.get_item("diamond_ring_common"))
	_wear(ItemDatabase.get_item("fire_gem_common"))
	EventBus.inventory_changed.emit(_menu._current_character_id)
	assert_has(_texts_in(panel._hero_slots), "Hands 1 / 2")
	assert_has(_texts_in(panel._hero_slots), "Rings 1 / 10")
	assert_eq(_taken_slots(panel).size(), 3, "a gem takes no slot")


func test_an_extra_arm_and_a_two_handed_weapon_show_in_the_hands() -> void:
	var panel: Control = _inventory_page()
	for placed in _backpack().get_all_placed_items().duplicate():
		_backpack().remove_item(placed)
	_wear(ItemDatabase.get_item("plant_arm_common"))
	var heavy: ItemData = ItemDatabase.get_item("sword_common").duplicate()
	heavy.hand_slots_required = 2
	_wear(heavy)
	EventBus.inventory_changed.emit(_menu._current_character_id)
	assert_has(_texts_in(panel._hero_slots), "Hands 1 / 2")
	assert_eq(_taken_slots(panel).size(), 1, "the vines hold it with one hand")
	_backpack().commands_plants = true
	EventBus.inventory_changed.emit(_menu._current_character_id)
	assert_has(_texts_in(panel._hero_slots), "Hands 2 / 3")
	assert_eq(_taken_slots(panel).size(), 2, "it fills both hands")


func test_slots_that_take_the_item_in_hand_light_up() -> void:
	var panel: Control = _inventory_page()
	assert_eq(_lit_slots(panel).size(), 0)
	panel._start_drag_from_stash(ItemDatabase.get_item("cloth_gloves_common"), 0)
	assert_eq(_lit_slots(panel).size(), 1)
	panel._cancel_drag()
	assert_eq(_lit_slots(panel).size(), 0)


func test_a_click_on_a_slot_lists_what_fits_it() -> void:
	var panel: Control = _inventory_page()
	for id in ["cloth_gloves_common", "gold_medallion_common", "fire_gem_common"]:
		GameManager.party.add_to_stash(ItemDatabase.get_item(id))
	panel._stash_panel.refresh(GameManager.party.stash)
	var all: int = panel._stash_panel._slots.size()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	_slot_tiles(panel)[1]._gui_input(click)  # the neck
	assert_eq(panel._stash_panel._slots.size(), 1)
	assert_eq(_lit_slots(panel).size(), 1, "the slot asked for stays lit")
	panel._hero_slots._on_tile_clicked([Enums.EquipmentCategory.NECKLACE])
	assert_eq(panel._stash_panel._slots.size(), all, "a second click shows everything")
	panel._hero_slots._on_tile_clicked([Enums.EquipmentCategory.NECKLACE])
	_tap(KEY_ESCAPE)
	assert_eq(_menu._current_tab, Menu.Tab.INVENTORY, "Esc first leaves the list")
	assert_eq(panel._stash_panel._slots.size(), all)
	assert_eq(_lit_slots(panel).size(), 0)


func test_pointing_at_a_taken_slot_lights_its_item() -> void:
	var panel: Control = _inventory_page()
	var worn: GridInventory.PlacedItem = _backpack().get_all_placed_items()[0]
	_taken_slots(panel)[0].mouse_entered.emit()
	assert_eq(panel._item_tooltip._current_placed, worn)
	_taken_slots(panel)[0].mouse_exited.emit()
	assert_null(panel._item_tooltip._current_placed)


func test_a_refused_swap_gives_everything_back() -> void:
	var panel: Control = _inventory_page()
	for placed in _backpack().get_all_placed_items().duplicate():
		_backpack().remove_item(placed)
	var medal: GridInventory.PlacedItem = _wear(ItemDatabase.get_item("gold_medallion_uncommon"))
	for i in range(2):
		_wear(ItemDatabase.get_item("dagger_lshaped_common"))
	var sword: ItemData = ItemDatabase.get_item("sword_common")
	GameManager.party.stash.append(sword)
	panel._start_drag_from_stash(sword, GameManager.party.stash.size() - 1)
	panel._try_place_item(medal.grid_position)
	assert_true(panel._drag.is_dragging(), "no hand left for the sword")
	assert_has(_backpack().get_all_placed_items(), medal)
	assert_eq(_backpack().get_item_at(medal.get_occupied_cells()[0]), medal)


func test_a_long_twin_merges_on_each_of_its_cells_only() -> void:
	var panel: Control = _inventory_page()
	var long_item: ItemData = ItemDatabase.get_item("skullcracker_common")
	for row in range(3):
		_backpack().clear()
		GameManager.party.stash.assign([long_item])
		var worn: GridInventory.PlacedItem = _wear(long_item)
		panel._start_drag_from_stash(long_item, 0)
		panel._drop_on_cell(worn.get_occupied_cells()[row])
		assert_eq(worn.item_data.rarity, long_item.rarity + 1, "on cell %d" % row)
		assert_eq(GameManager.party.stash.size(), 0)
	var last: GridInventory.PlacedItem = _backpack().get_all_placed_items()[0]
	last.item_data = long_item
	panel._start_drag_from_grid(_wear(ItemDatabase.get_item("gold_medallion_uncommon")))
	assert_null(panel._twin_at(last.get_occupied_cells()[0]), "another item is no twin")
	panel._cancel_drag()


func test_twins_merge_in_the_stash() -> void:
	var panel: Control = _inventory_page()
	var party: Party = GameManager.party
	var sword: ItemData = ItemDatabase.get_item("sword_common")
	for from_backpack in [false, true]:
		party.stash.assign([sword, sword])
		if from_backpack:
			for placed in _backpack().get_all_placed_items().duplicate():
				_backpack().remove_item(placed)
			party.stash.assign([sword])
			panel._start_drag_from_grid(_wear(sword))
		else:
			panel._start_drag_from_stash(sword, 0)
		assert_false(panel._merge_in_stash({"item": sword, "index": 0}), "not on a simple click")
		panel._drag_travelled = true
		assert_true(panel._merge_in_stash({"item": sword, "index": 0}))
		assert_eq(party.stash.size(), 1)
		assert_eq(party.stash[0].rarity, sword.rarity + 1)


func test_merge_preview_goes_away_with_the_twin() -> void:
	var tooltip: PanelContainer = _inventory_page()._item_tooltip
	var sword: ItemData = ItemDatabase.get_item("sword_common")
	tooltip.show_merge_preview(sword, GameManager.party.stash)
	assert_true(tooltip._merge_section.visible)
	tooltip.show_for_item(sword)
	assert_false(tooltip._merge_section.visible)


func test_esc_that_closes_the_discard_dialog_stays_on_the_page() -> void:
	var panel: Control = _inventory_page()
	panel._dialog_esc = true
	_tap(KEY_ESCAPE)
	assert_eq(_menu._current_tab, Menu.Tab.INVENTORY)
	_tap(KEY_ESCAPE)
	assert_eq(_menu._current_tab, Menu.HOME)


func test_right_click_learns_a_blueprint_once() -> void:
	var item := ItemData.new()
	item.id = "test_blueprint"
	item.item_type = Enums.ItemType.BLUEPRINT
	assert_true(ItemUse.use_on(item, _menu._current_character_id)["used"])
	assert_false(ItemUse.use_on(item, _menu._current_character_id)["used"])


func test_search_hides_the_other_items_until_esc() -> void:
	var stash: PanelContainer = _inventory_page()._stash_panel
	stash._on_search_changed("sword")
	assert_true(stash.matches(ItemDatabase.get_item("sword_common")))
	assert_false(stash.matches(ItemDatabase.get_item("potion_common")))
	assert_true(stash.leave_search())
	assert_true(stash.matches(ItemDatabase.get_item("potion_common")))


func test_right_click_drinks_a_potion_only_when_hurt() -> void:
	var panel: Control = _inventory_page()
	var party: Party = GameManager.party
	var potion: ItemData = ItemDatabase.get_item("potion_common")
	party.stash.append(potion)
	panel._on_stash_item_use_requested(potion, party.stash.size() - 1)
	assert_has(party.stash, potion, "a hero in full health keeps it")
	var count: int = party.stash.size()
	party.character_vitals[_menu._current_character_id]["current_hp"] = 10
	panel._on_stash_item_use_requested(potion, party.stash.size() - 1)
	assert_eq(party.stash.size(), count - 1)
	assert_gt(party.get_current_hp(_menu._current_character_id), 10)


# --- Helpers ----------------------------------------------------------------

func _close_tutorials() -> void:
	while TutorialManager.is_showing():
		TutorialManager._dismiss()


func _inventory_page() -> Control:
	_menu.open_tab(Menu.Tab.INVENTORY)
	return _menu._views[Menu.Tab.INVENTORY]


func _taken_slots(panel: Control) -> Array:
	return _slot_tiles(panel).filter(func(tile: Control) -> bool: return tile.taken)


func _lit_slots(panel: Control) -> Array:
	return _slot_tiles(panel).filter(func(tile: Control) -> bool: return tile.outline.a > 0.0)


func _slot_tiles(panel: Control) -> Array:
	return panel._hero_slots.get_children().filter(func(node: Node) -> bool: return not node is Label)


func _hero() -> CharacterData:
	return GameManager.party.roster[_menu._current_character_id]


func _backpack() -> GridInventory:
	return GameManager.party.grid_inventories[_menu._current_character_id]


func _shown(stat: Enums.Stat) -> int:
	return _menu._plate.get_shown_stats()[stat]


func _stash_index_of_a_fitting_item() -> int:
	for i in range(GameManager.party.stash.size()):
		if not ItemPlacer.find_best(_backpack(), GameManager.party.stash[i]).is_empty():
			return i
	return -1


func _wear_hp_amulet(amount: float) -> GridInventory.PlacedItem:
	for placed in _backpack().get_all_placed_items().duplicate():
		_backpack().remove_item(placed)
	var amulet: ItemData = ItemDatabase.get_item("gold_medallion_uncommon").duplicate()
	var bonus := StatModifier.new()
	bonus.value = amount
	amulet.stat_modifiers = [bonus] as Array[StatModifier]
	return _wear(amulet)


func _wear(item: ItemData) -> GridInventory.PlacedItem:
	var place: Dictionary = ItemPlacer.find_best(_backpack(), item)
	return _backpack().place_item(item, place["pos"], place["rotation"])


## Press and release, through the viewport like a real key.
func _tap(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		get_viewport().push_input(event)


# --- Spells -----------------------------------------------------------------

func test_the_spells_page_sorts_ready_apart_and_unknown() -> void:
	var page: Control = _open_spells_of_a_mage()
	assert_true(page._entries[0]["ready"])
	assert_eq(page._entries[0]["title"], "Fire Bolt")
	assert_true(page._entries[0]["new"])
	for entry in page._entries.slice(1):
		assert_false(entry["ready"])
		assert_eq(entry["known"], entry["title"] != "???")


func test_an_unknown_recipe_shows_its_item_but_does_not_name_its_gems() -> void:
	var page: Control = _open_spells_of_a_mage()
	var unknown: Dictionary = page._entries[-1]
	assert_false(unknown["known"])
	assert_not_null(unknown["tiles"][0]["item"])
	assert_eq(unknown["tiles"].size(), 1 + unknown["recipe"].get_gem_count())
	for tile in unknown["tiles"].slice(1):
		assert_null(tile["item"])
		assert_false(tile["in_place"])


func test_up_and_down_go_round_the_spells() -> void:
	var page: Control = _open_spells_of_a_mage()
	page._move_selection(-1)
	assert_eq(page._selected, page._entries.size() - 1)
	page._move_selection(1)
	assert_eq(page._selected, 0)


func test_a_ready_spell_is_shown_in_the_backpack() -> void:
	var page: Control = _open_spells_of_a_mage()
	page._show_in_backpack()
	assert_eq(_menu._current_tab, Menu.Tab.INVENTORY)
	await wait_process_frames(3)
	var panel: Control = _menu._views[Menu.Tab.INVENTORY]
	assert_eq(panel._item_tooltip._current_item.id, "staff_common")


func test_a_discovery_is_told_and_leaves_with_the_menu() -> void:
	_open_spells_of_a_mage()
	assert_true(_menu._banner.is_showing())
	_menu._close()
	assert_false(_menu._banner.is_showing())


## The mage's backpack holds only a staff and a fire gem linked to it.
func _open_spells_of_a_mage() -> Control:
	var bag: GridInventory = GameManager.party.grid_inventories["mage"]
	for placed in bag.get_all_placed_items().duplicate():
		bag.remove_item(placed)
	var staff: ItemData = ItemDatabase.get_item("staff_common")
	var gem: ItemData = ItemDatabase.get_item("fire_gem_common")
	var at: Dictionary = ItemPlacer.find_best(bag, staff)
	bag.place_item(staff, at["pos"], at["rotation"])
	at = ItemPlacer.find_best(bag, gem)
	bag.place_item(gem, at["pos"], at["rotation"])
	EventBus.inventory_changed.emit("mage")
	_menu._select_character("mage")
	_menu.open_tab(Menu.Tab.SPELLS)
	return _menu._views[Menu.Tab.SPELLS]
