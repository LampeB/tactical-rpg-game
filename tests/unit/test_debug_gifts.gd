extends GutTest
## What the debug window gives, and how it finds an item.

var _party: Party


func before_each() -> void:
	_party = Party.new()
	_party.add_to_roster(CharacterDatabase.get_character("warrior"))


func _get_weapon() -> ItemData:
	return DebugGifts.find_items(ItemDatabase.get_all_items(), "", Enums.ItemType.ACTIVE_TOOL)[0]


func _count_in_backpack(item: ItemData) -> int:
	return _party.grid_inventories["warrior"].get_all_placed_items().filter(
		func(placed: GridInventory.PlacedItem) -> bool: return placed.item_data == item).size()


func test_the_stash_takes_every_copy() -> void:
	var item: ItemData = _get_weapon()
	assert_eq(DebugGifts.give_item(_party, item, 5), 5)
	assert_eq(_party.stash.count(item), 5)


func test_a_full_stash_takes_what_it_can() -> void:
	var item: ItemData = _get_weapon()
	DebugGifts.give_item(_party, item, Constants.MAX_STASH_SLOTS - 2)
	assert_eq(DebugGifts.give_item(_party, item, 5), 2)
	assert_eq(_party.stash.size(), Constants.MAX_STASH_SLOTS)
	assert_eq(DebugGifts.explain_refusal(_party, item, ""), "The stash is full")


func test_a_backpack_takes_only_what_fits_and_the_stash_nothing() -> void:
	var potion: ItemData = DebugGifts.find_items(
		ItemDatabase.get_all_items(), "", Enums.ItemType.CONSUMABLE)[0]
	var given: int = DebugGifts.give_item(_party, potion, 200, "warrior")
	assert_between(given, 1, 199)
	assert_eq(_count_in_backpack(potion), given)
	assert_true(_party.stash.is_empty())
	assert_ne(DebugGifts.explain_refusal(_party, potion, "warrior"), "")


func test_nobody_takes_anything_for_an_unknown_hero() -> void:
	assert_eq(DebugGifts.give_item(_party, _get_weapon(), 1, "nobody"), 0)


func test_a_quest_item_goes_to_its_own_pocket() -> void:
	var berry: ItemData = ItemDatabase.get_item("moonberry")
	assert_eq(DebugGifts.give_item(_party, berry, 3, "warrior"), 3)
	assert_eq(_party.get_quest_item_count("moonberry"), 3)
	assert_eq(_count_in_backpack(berry), 0)
	assert_true(_party.stash.is_empty())


func test_the_filters_add_up() -> void:
	var all: Array = ItemDatabase.get_all_items()
	assert_eq(DebugGifts.find_items(all, "").size(), all.size())
	var found: Array[ItemData] = DebugGifts.find_items(
		all, "SWORD", Enums.ItemType.ACTIVE_TOOL, Enums.Rarity.RARE)
	assert_false(found.is_empty())
	for item in found:
		assert_true(item.display_name.containsn("sword") or item.id.containsn("sword"))
		assert_eq(item.item_type, Enums.ItemType.ACTIVE_TOOL)
		assert_eq(item.rarity, Enums.Rarity.RARE)


func test_an_item_is_found_by_its_id() -> void:
	var found: Array[ItemData] = DebugGifts.find_items(ItemDatabase.get_all_items(), "moonberry")
	assert_eq(found[0].id, "moonberry")
