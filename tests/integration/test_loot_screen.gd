extends GutTest
## The loot screen: taking, leaving behind, and going with the rest.

const LootScene := preload("res://scenes/loot/loot.tscn")

var _loot: Control
var _page: Control


func before_each() -> void:
	while TutorialManager.is_showing():  # left by the test of another scene
		TutorialManager._dismiss()
	get_tree().paused = false
	GameManager.new_game()
	GameManager.set_flag("tutorial_first_loot", true)
	for id in GameManager.party.grid_inventories:
		var inventory: GridInventory = GameManager.party.grid_inventories[id]
		for placed in inventory.get_all_placed_items().duplicate():
			inventory.remove_item(placed)
	_stash().assign([ItemDatabase.get_item("mace_common")])
	_loot = LootScene.instantiate()
	add_child_autofree(_loot)
	_loot.receive_data({"loot": [ItemDatabase.get_item("sword_common"),
		ItemDatabase.get_item("potion_common"), ItemDatabase.get_item("dagger_common")],
		"gold": 35, "source": "chest"})
	_page = _loot._page
	watch_signals(_page)


func _stash() -> Array:
	return GameManager.party.stash


func _spoils() -> Array[ItemData]:
	return _page._haul.items


func _bag() -> Array:
	return _page._inventory().get_all_placed_items().map(
		func(placed: GridInventory.PlacedItem) -> ItemData: return placed.item_data)


func _find(id: String) -> int:
	for i in range(_spoils().size()):
		if _spoils()[i].id == id:
			return i
	return -1


func _take(id: String) -> ItemData:
	var index: int = _find(id)
	var item: ItemData = _spoils()[index]
	_page._on_spoil_clicked(item, index)
	return item


func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	get_viewport().push_input(event)


func test_the_screen_tells_what_was_won() -> void:
	assert_eq(_loot._sign.text, "Chest")
	assert_string_contains(_loot._gold.text, "(+35)")
	assert_eq(_page._action.text, "Take 3 and go")


func test_what_is_left_untouched_goes_to_the_stash_on_leaving() -> void:
	await wait_seconds(0.8)  # the greeting
	_press(KEY_ENTER)
	assert_eq(_stash().size(), 4)
	assert_signal_emitted(_page, "departed")


func test_the_party_goes_only_once() -> void:
	await wait_seconds(0.8)
	watch_signals(EventBus)
	var word: String = _page._action.text
	_press(KEY_ENTER)
	_press(KEY_ENTER)
	_page.depart()
	assert_eq(_page._action.text, word, "the button does not change while the screen leaves")
	assert_signal_emit_count(_page, "departed", 1)
	assert_signal_emit_count(EventBus, "loot_screen_closed", 1)


func test_enter_in_the_search_and_space_do_not_leave() -> void:
	await wait_seconds(0.8)
	_press(KEY_SPACE)
	_page._focus_search()
	_press(KEY_ENTER)
	assert_signal_not_emitted(_page, "departed")


func test_a_right_click_leaves_an_item_and_takes_it_again() -> void:
	var potion: int = _find("potion_common")
	_page._on_spoil_refused(_spoils()[potion], potion)
	assert_eq(_page._action.text, "Take 2 and go")
	_page._on_spoil_refused(_spoils()[potion], potion)
	assert_eq(_page._action.text, "Take 3 and go")
	_page._on_spoil_refused(_spoils()[potion], potion)
	_page.depart()
	assert_false(_stash().any(func(item: ItemData) -> bool: return item.id == "potion_common"))


func test_a_full_stash_keeps_the_party_until_something_is_left() -> void:
	while _stash().size() < Constants.MAX_STASH_SLOTS - 2:
		_stash().append(ItemDatabase.get_item("potion_common"))
	EventBus.stash_changed.emit()
	assert_eq(_page._action.text, "Leave 1 here")
	assert_true(_page._action.disabled)
	_page.show_counter(false)
	_page.depart()
	assert_signal_not_emitted(_page, "departed")
	assert_true(_page.is_counter_shown(), "back to what there is to choose from")
	assert_eq(_spoils().size(), 3)
	_page._on_spoil_refused(_spoils()[0], 0)
	_page.depart()
	assert_signal_emitted(_page, "departed")
	assert_eq(_stash().size(), Constants.MAX_STASH_SLOTS)


func test_a_double_click_equips_a_spoil() -> void:
	var index: int = _find("sword_common")
	var sword: ItemData = _spoils()[index]
	_page._on_spoil_double_clicked(sword, index)
	assert_has(_bag(), sword)
	assert_eq(_find("sword_common"), -1)
	assert_eq(_stash().size(), 1)


func test_a_double_click_without_room_changes_nothing() -> void:
	var potion: ItemData = ItemDatabase.get_item("potion_common")
	var place: Dictionary = ItemPlacer.find_best(_page._inventory(), potion)
	while not place.is_empty():
		_page._inventory().place_item(potion, place["pos"], place["rotation"])
		place = ItemPlacer.find_best(_page._inventory(), potion)
	_page._on_spoil_double_clicked(_spoils()[0], 0)
	assert_eq(_spoils().size(), 3)
	assert_false(_page._drag.is_dragging())


func test_a_spoil_put_down_goes_back_with_its_mark() -> void:
	var index: int = _find("sword_common")
	_page._on_spoil_refused(_spoils()[index], index)
	_take("sword_common")
	_page._cancel_drag()
	assert_eq(_page._haul.list_left(), {index: true})


func test_delete_leaves_the_spoil_in_hand() -> void:
	_take("sword_common")
	_page._ask_to_discard_dragged()
	assert_false(_page._discard_dialog.visible)
	assert_eq(_page._haul.list_left(), {_find("sword_common"): true})


func test_a_spoil_dropped_in_the_stash_is_stored_at_once() -> void:
	var sword: ItemData = _take("sword_common")
	_page._return_to_stash()
	assert_eq(_stash().back(), sword)
	assert_eq(_spoils().size(), 2)


func test_a_spoil_merges_with_its_twin_in_the_stash() -> void:
	_stash().assign([ItemDatabase.get_item("sword_common")])
	_take("sword_common")
	_page._drag_travelled = true
	assert_true(_page._merge_in_stash({"index": 0, "item": _stash()[0]}))
	assert_eq(_stash().size(), 1)
	assert_eq(_stash()[0].rarity, Enums.Rarity.UNCOMMON)


func test_an_item_of_the_party_put_on_the_spoils_is_not_lost() -> void:
	await wait_process_frames(2)
	var mace: ItemData = _stash()[0]
	_page._start_drag_from_stash(mace, 0)
	_page._on_mouse_released(_page._counter.get_global_rect().get_center())
	assert_has(_spoils(), mace)
	assert_true(_stash().is_empty())
	_page.depart()
	assert_has(_stash(), mace)


func test_an_item_in_hand_goes_too_when_the_party_leaves() -> void:
	var sword: ItemData = _take("sword_common")
	_page.depart()
	assert_has(_stash(), sword)


func test_a_right_click_with_an_item_in_hand_uses_nothing() -> void:
	var blueprint := ItemData.new()
	blueprint.id = "test_blueprint"
	blueprint.item_type = Enums.ItemType.BLUEPRINT
	_take("sword_common")
	_page._on_stash_item_use_requested(blueprint, 0)
	_page._on_spoil_refused(_spoils()[0], 0)
	assert_false(GameManager.has_flag("test_blueprint"))
	assert_true(_page._haul.list_left().is_empty())


func test_an_empty_find_lets_the_party_go() -> void:
	_page.open_haul(LootHaul.new([]))
	assert_eq(_page._action.text, "Go on")
	_page.depart()
	assert_signal_emitted(_page, "departed")
	assert_eq(_stash().size(), 1)


# === In a dungeon: the spoils lie in the room ===

## Opens a find with the stash closed. Returns what lies on the ground.
func _open_in_dungeon(found: Array, lying: Array = []) -> Array:
	GameManager.party.close_stash(lying)
	_loot = LootScene.instantiate()
	add_child_autofree(_loot)
	_loot.receive_data({"loot": found, "source": "dungeon", "title": "Vault"})
	_page = _loot._page
	watch_signals(_page)
	return lying


func test_in_a_dungeon_the_find_lies_on_the_ground_before_what_was_there() -> void:
	var mace: ItemData = ItemDatabase.get_item("mace_common")
	var sword: ItemData = ItemDatabase.get_item("sword_common")
	var ground: Array = _open_in_dungeon([sword], [mace])
	assert_eq(ground, [sword, mace])
	assert_eq(_page._action.text, "Leave 2 here")
	assert_string_contains(_page._stash_panel._name_label.text, "On the ground")
	assert_false(_page._counter_word.visible)
	_page.show_counter(true)
	assert_false(_page.is_counter_shown(), "there is only one list")


func test_in_a_dungeon_what_is_not_taken_stays() -> void:
	var sword: ItemData = ItemDatabase.get_item("sword_common")
	var potion: ItemData = ItemDatabase.get_item("potion_common")
	var ground: Array = _open_in_dungeon([sword, potion])
	_page._on_stash_item_double_clicked(sword, ground.find(sword))
	assert_has(_bag(), sword)
	_page.depart()
	assert_signal_emitted(_page, "departed")
	assert_eq(ground, [potion])
	assert_eq(_stash().size(), 1, "nothing went to the stash")


func test_in_a_dungeon_the_party_can_put_down_its_own_item() -> void:
	var ground: Array = _open_in_dungeon([])
	assert_eq(_page._action.text, "Go on")
	var sword: ItemData = ItemDatabase.get_item("sword_common")
	var place: Dictionary = ItemPlacer.find_best(_page._inventory(), sword)
	var placed: GridInventory.PlacedItem = _page._inventory().place_item(sword, place["pos"], place["rotation"])
	_page._on_grid_cell_double_clicked(placed.get_occupied_cells()[0])
	assert_eq(ground, [sword])
	assert_eq(_page._action.text, "Leave 1 here")
	assert_does_not_have(_bag(), sword)


func test_the_ground_takes_more_than_the_stash() -> void:
	var ground: Array = []
	for i in range(Constants.MAX_STASH_SLOTS):
		ground.append(ItemDatabase.get_item("potion_common"))
	_open_in_dungeon([ItemDatabase.get_item("sword_common")], ground)
	assert_eq(ground.size(), Constants.MAX_STASH_SLOTS + 1)
	_page.depart()
	assert_signal_emitted(_page, "departed")


func test_a_carried_catalyst_merges_on_the_ground() -> void:
	var twin: ItemData = ItemDatabase.get_item("sword_common")
	while ItemUpgradeSystem.requires_catalyst(twin.rarity, twin.item_type).is_empty():
		twin = ItemUpgradeSystem.create_upgraded_item(twin)
	var catalyst: ItemData = ItemDatabase.get_item(
		ItemUpgradeSystem.requires_catalyst(twin.rarity, twin.item_type))
	GameManager.party.close_stash([])
	assert_string_contains(GameManager.party.receive(catalyst), "backpack")
	var ground: Array = _open_in_dungeon([twin, twin.duplicate()])
	_page._on_stash_item_clicked(ground[0], 0)
	_page._drag_travelled = true
	assert_true(_page._merge_in_stash({"index": 0, "item": ground[0]}))
	assert_eq(ground.size(), 1)
	assert_eq(ground[0].rarity, twin.rarity + 1)
	assert_does_not_have(GameManager.party.list_carried(), catalyst)


## A ground item merged on its twin of the backpack leaves the ground.
func _merge_on_backpack_twin(twin: ItemData) -> void:
	var place: Dictionary = ItemPlacer.find_best(_page._inventory(), twin)
	var placed: GridInventory.PlacedItem = _page._inventory().place_item(twin, place["pos"], place["rotation"])
	_page._on_stash_item_clicked(GameManager.party.get_store()[0], 0)
	_page._perform_item_upgrade(_page._inventory(), placed)
	assert_eq(placed.item_data.rarity, twin.rarity + 1)


func test_the_last_item_merged_in_a_backpack_empties_the_ground() -> void:
	var sword: ItemData = ItemDatabase.get_item("sword_common")
	var ground: Array = _open_in_dungeon([sword])
	watch_signals(EventBus)
	_merge_on_backpack_twin(sword.duplicate())
	assert_true(ground.is_empty())
	assert_signal_emitted(EventBus, "stash_changed", "the sack goes away")
	assert_eq(_page._action.text, "Go on")


func test_a_carried_catalyst_merges_in_a_backpack() -> void:
	var twin: ItemData = ItemDatabase.get_item("sword_common")
	while ItemUpgradeSystem.requires_catalyst(twin.rarity, twin.item_type).is_empty():
		twin = ItemUpgradeSystem.create_upgraded_item(twin)
	var catalyst: ItemData = ItemDatabase.get_item(
		ItemUpgradeSystem.requires_catalyst(twin.rarity, twin.item_type))
	GameManager.party.close_stash([])
	GameManager.party.receive(catalyst)
	_open_in_dungeon([twin])
	_merge_on_backpack_twin(twin.duplicate())
	assert_does_not_have(GameManager.party.list_carried(), catalyst)
