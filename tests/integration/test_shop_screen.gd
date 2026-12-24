extends GutTest
## The merchant's screen: buying, selling and leaving with an item in hand.

const StashPanelScript := preload("res://scenes/inventory/ui/stash_panel.gd")
const ShopScene := preload("res://scenes/shop/shop_ui.tscn")

var _shop: Control
var _page: Control


func before_each() -> void:
	while TutorialManager.is_showing():  # left by the test of another scene
		TutorialManager._dismiss()
	get_tree().paused = false
	GameManager.new_game()
	GameManager.set_flag("tutorial_first_shop", true)
	GameManager.gold = 1000
	_shop = ShopScene.instantiate()
	add_child_autofree(_shop)
	_shop.receive_data({"shop_id": "merchant_general"})
	_page = _shop._page


func _goods() -> Array[ItemData]:
	return _page._visit.goods


func _stash() -> Array:
	return GameManager.party.stash


func _take(index: int) -> ItemData:
	var good: ItemData = _goods()[index]
	_page._on_good_clicked(good, index)
	return good


func _find_good(id: String) -> int:
	for i in range(_goods().size()):
		if _goods()[i].id == id:
			return i
	return -1


## Drops the item in hand with its first cell on `place`.
func _drop_at(place: Dictionary) -> void:
	_page._drag.rotation = place["rotation"]
	_page._drag_preview.setup(_page._drag.item, place["rotation"])
	_page._drop_on_cell(place["pos"] + _page._drag_preview.get_center_cell_offset())


func test_a_double_click_buys_for_the_backpack() -> void:
	var count: int = _goods().size()
	var good: ItemData = _goods()[0]
	var price: int = _page._visit.get_buy_price(good)
	_page._on_good_double_clicked(good, 0)
	assert_eq(GameManager.gold, 1000 - price)
	assert_eq(_goods().size(), count - 1)
	assert_true(_page._inventory().get_all_placed_items().any(
		func(placed: GridInventory.PlacedItem) -> bool: return placed.item_data == good))


func test_what_fits_nowhere_is_bought_for_the_stash() -> void:
	var sword: ItemData = ItemDatabase.get_item("sword_common")
	var place: Dictionary = ItemPlacer.find_best(_page._inventory(), sword)
	_page._inventory().place_item(sword, place["pos"], place["rotation"])
	var index: int = _find_good("mace_common")
	assert_gt(index, -1)
	var mace: ItemData = _goods()[index]
	_page._on_good_double_clicked(mace, index)
	assert_eq(_stash().back(), mace)
	assert_false(_page._drag.is_dragging())


func test_a_poor_party_leaves_the_good_on_the_stall() -> void:
	GameManager.gold = 0
	var before: Array = _goods().duplicate()
	var bag: int = _page._inventory().get_all_placed_items().size()
	_page._on_good_double_clicked(before[2], 2)
	_take(2)
	_drop_at(ItemPlacer.find_best(_page._inventory(), before[2]))
	_take(1)
	_page._return_to_stash()
	_page._cancel_drag()
	assert_eq(_goods(), before)
	assert_eq(_page._inventory().get_all_placed_items().size(), bag)
	assert_eq(GameManager.gold, 0)


func test_a_good_that_cannot_stay_where_it_is_dropped_costs_nothing() -> void:
	var before: Array = _goods().duplicate()
	_take(0)
	_page._drop_on_cell(Vector2i(-5, -5))
	assert_eq(_goods(), before)
	assert_eq(GameManager.gold, 1000)


func test_a_good_dropped_in_the_backpack_is_paid_once() -> void:
	var good: ItemData = _take(0)
	var price: int = _page._visit.get_buy_price(good)
	_drop_at(ItemPlacer.find_best(_page._inventory(), good))
	assert_eq(GameManager.gold, 1000 - price)
	assert_does_not_have(_stash(), good)


func test_in_a_dungeon_a_good_put_down_lies_on_the_ground() -> void:
	var ground: Array = []
	var stash: Array = _stash().duplicate()
	GameManager.party.close_stash(ground)
	EventBus.stash_changed.emit()
	var good: ItemData = _take(0)
	_page._return_to_stash()
	assert_eq(ground, [good])
	assert_eq(_stash(), stash)


func test_a_full_stash_takes_nothing() -> void:
	while _stash().size() < Constants.MAX_STASH_SLOTS:
		_stash().append(ItemDatabase.get_item("potion_common"))
	var good: ItemData = _take(0)
	_page._return_to_stash()
	assert_eq(GameManager.gold, 1000)
	_page._cancel_drag()
	assert_eq(_goods()[0], good)


func test_a_double_click_sells_from_the_backpack_and_from_the_stash() -> void:
	var worn: GridInventory.PlacedItem = _page._inventory().get_all_placed_items()[0]
	_page._on_grid_cell_double_clicked(worn.get_occupied_cells()[0])
	assert_does_not_have(_page._inventory().get_all_placed_items(), worn)
	assert_eq(_goods()[0], worn.item_data)
	var count: int = _stash().size()
	_page._on_stash_item_double_clicked(_stash()[0], 0)
	assert_eq(_stash().size(), count - 1)
	assert_eq(_page._visit.list_sold().size(), 2)
	assert_gt(GameManager.gold, 1000)


func test_a_good_in_hand_goes_back_on_the_stall_when_leaving() -> void:
	var before: Array = _goods().duplicate()
	_take(3)
	_shop.visible = false
	assert_eq(_goods(), before)


func test_another_hero_puts_the_good_down() -> void:
	var before: Array = _goods().duplicate()
	_take(3)
	_shop._cycle_hero(1)
	assert_eq(_goods(), before)
	assert_eq(_page._current_character_id, GameManager.party.squad[1])


func test_a_good_bought_on_its_twin_merges_with_it() -> void:
	var inv: GridInventory = _page._inventory()
	for placed in inv.get_all_placed_items().duplicate():
		inv.remove_item(placed)
	var index: int = _find_good("dagger_common")
	var dagger: ItemData = ItemDatabase.get_item("dagger_common")
	var place: Dictionary = ItemPlacer.find_best(inv, dagger)
	var twin: GridInventory.PlacedItem = inv.place_item(dagger, place["pos"], place["rotation"])
	_take(index)
	_page._drop_on_cell(twin.get_occupied_cells()[0])
	assert_lt(GameManager.gold, 1000)
	assert_eq(inv.get_all_placed_items().size(), 1)
	assert_gt(inv.get_all_placed_items()[0].item_data.rarity, dagger.rarity)


func test_the_search_and_the_slots_act_on_the_list_shown() -> void:
	assert_eq(_page._shown_list(), _page._counter)
	_page.show_counter(false)
	assert_eq(_page._shown_list(), _page._stash_panel)
	_page._stash_panel._on_search_changed("potion")
	assert_true(_page.handle_back())
	assert_false(_page.handle_back())


func test_an_item_dropped_on_a_slot_of_the_hero_goes_in_the_backpack() -> void:
	var index: int = _find_good("cloth_gloves_common")
	var gloves: ItemData = _take(index)
	_page._drop_at_best_place()
	assert_eq(_page._inventory().get_equipped_armor_slots()[gloves.armor_slot].item_data, gloves)
	assert_lt(GameManager.gold, 1000)


func test_spells_found_at_the_merchant_are_told() -> void:
	var recipes: Array[SpellRecipe] = [SpellBook.get_recipes()[0]]
	EventBus.spells_discovered.emit("warrior", recipes)
	assert_true(_shop._banner.is_showing())


func test_delete_with_a_good_in_hand_discards_nothing() -> void:
	var goods: Array = _goods().duplicate()
	var stash: Array = _stash().duplicate()
	_take(1)
	_page._ask_to_discard_dragged()
	assert_false(_page._discard_dialog.visible)
	assert_false(_page._drag.is_dragging())
	assert_eq(_goods(), goods)
	assert_eq(_stash(), stash)


func test_a_twin_without_the_catalyst_says_what_is_missing() -> void:
	var dagger: ItemData = ItemDatabase.get_item("dagger_uncommon")
	if ItemUpgradeSystem.requires_catalyst(dagger.rarity, dagger.item_type).is_empty():
		dagger = ItemDatabase.get_item("dagger_rare")
	_stash().clear()
	_goods().push_front(dagger)
	var inv: GridInventory = _page._inventory()
	for placed in inv.get_all_placed_items().duplicate():
		inv.remove_item(placed)
	var place: Dictionary = ItemPlacer.find_best(inv, dagger)
	var twin: GridInventory.PlacedItem = inv.place_item(dagger, place["pos"], place["rotation"])
	_take(0)
	_page._drop_on_cell(twin.get_occupied_cells()[0])
	assert_string_starts_with(_shop._toast.text, "Requires")
	assert_eq(_goods()[0], dagger)
	assert_eq(GameManager.gold, 1000)


func test_a_drop_acts_on_what_is_under_the_cursor() -> void:
	await wait_process_frames(2)
	var on_stall: Vector2 = _page._counter.get_global_rect().get_center()
	var on_stash_word: Vector2 = _page._stash_word.get_global_rect().get_center()
	var good: ItemData = _take(0)
	_page._on_mouse_released(on_stash_word)
	assert_eq(_stash().back(), good)
	var count: int = _goods().size()
	_page._start_drag_from_stash(_stash()[0], 0)
	_page._on_mouse_released(on_stall)
	assert_eq(_goods().size(), count + 1)
	_take(0)
	_page._on_mouse_released(on_stall)
	assert_eq(_goods().size(), count + 1, "a good dropped on the stall is not bought")


func test_the_hero_chosen_during_the_greeting_is_the_one_shown() -> void:
	assert_eq(_page.process_mode, Node.PROCESS_MODE_DISABLED)
	_shop._cycle_hero(1)
	await wait_seconds(0.9)
	assert_eq(_page.process_mode, Node.PROCESS_MODE_INHERIT)
	assert_true(_shop._stage._heroes[_shop._character_id].focused)


func test_tab_changes_the_list() -> void:
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	_shop._input(tab)
	assert_false(_page.is_counter_shown())
	_shop._input(tab)
	assert_true(_page.is_counter_shown())


func test_a_good_does_not_merge_in_the_stash() -> void:
	_give_dagger_twin()
	var stash: Array = _stash().duplicate()
	_take(0)
	assert_false(_page._merge_in_stash({"index": 0, "item": _stash()[0]}))
	assert_eq(_stash(), stash)


func _give_dagger_twin() -> void:
	var dagger: ItemData = ItemDatabase.get_item("dagger_common")
	_stash().assign([dagger])
	_goods().push_front(dagger)


func test_a_good_already_paid_goes_to_the_stash() -> void:
	var good: ItemData = _take(0)
	assert_true(_page._pay())
	_page._cancel_drag()
	assert_eq(_stash().back(), good)
	assert_does_not_have(_goods(), good)


func test_a_drop_on_a_lit_slot_of_the_hero_equips() -> void:
	await wait_process_frames(2)
	var inv: GridInventory = _page._inventory()
	for placed in inv.get_all_placed_items().duplicate():
		inv.remove_item(placed)
	var good: ItemData = _take(_find_good("sword_common"))
	_page._refresh_slots()
	var at := Vector2.INF
	for tile in _page._hero_slots.get_children():
		if tile is Control and _page._hero_slots.takes_held_at(tile.get_global_rect().get_center()):
			at = tile.get_global_rect().get_center()
	assert_ne(at, Vector2.INF)
	_page._on_mouse_released(at)
	assert_eq(inv.get_all_placed_items()[0].item_data, good)


func test_esc_undoes_one_step_before_leaving() -> void:
	_page.show_counter(false)
	_page._focus_search()
	_page._stash_panel._on_search_changed("sword")
	assert_true(_page.handle_back())
	assert_false(_page.handle_back())


func test_the_order_chosen_on_one_list_is_the_order_of_the_other() -> void:
	_page._counter._on_sort_pressed(StashPanelScript.SortKey.RARITY)
	_page.show_counter(false)
	var text: String = _page._stash_panel._sort_buttons[StashPanelScript.SortKey.RARITY].text
	StashPanelScript._sort_primary = StashPanelScript.SortKey.NONE
	StashPanelScript._sort_ascending = true
	assert_string_contains(text, "▲")


func test_an_item_held_over_a_word_opens_its_list() -> void:
	await wait_process_frames(2)
	_page._open_list_at(_page._stash_word.get_global_rect().get_center())
	assert_false(_page.is_counter_shown())
	_page._open_list_at(_page._counter_word.get_global_rect().get_center())
	assert_true(_page.is_counter_shown())


func test_what_a_slot_listed_ends_with_the_list() -> void:
	_page._hero_slots._on_tile_clicked([Enums.EquipmentCategory.HELMET])
	assert_true(_page._counter.is_showing_fitting())
	_page.show_counter(false)
	_page.show_counter(true)
	assert_false(_page._counter.is_showing_fitting())
	assert_true(_page._hero_slots._listed.is_empty())
