extends GutTest
## What the party keeps of what it found, and what the stash can take.

var _party: Party


func before_each() -> void:
	_party = Party.new()


func _make_item(id: String, rarity: Enums.Rarity = Enums.Rarity.COMMON) -> ItemData:
	var item := ItemData.new()
	item.id = id
	item.rarity = rarity
	return item


func _list_ids(items: Array) -> Array:
	return items.map(func(item: ItemData) -> String: return item.id)


func _fill_stash(free: int) -> void:
	while _party.stash.size() < Constants.MAX_STASH_SLOTS - free:
		_party.stash.append(_make_item("junk"))


func test_the_rarest_items_come_first() -> void:
	var haul := LootHaul.new([_make_item("a"), _make_item("b", Enums.Rarity.RARE)])
	assert_eq(_list_ids(haul.items), ["b", "a"])


func test_everything_goes_to_the_stash_except_what_is_left() -> void:
	var haul := LootHaul.new([_make_item("a"), _make_item("b"), _make_item("c")])
	haul.toggle(haul.items.find_custom(func(item: ItemData) -> bool: return item.id == "b"))
	assert_eq(haul.count_kept(), 2)
	assert_true(haul.store(_party))
	assert_eq_deep(_list_ids(_party.stash).size(), 2)
	assert_does_not_have(_list_ids(_party.stash), "b")
	assert_true(haul.items.is_empty())


func test_a_stash_too_full_takes_nothing_until_enough_is_left() -> void:
	_fill_stash(1)
	var haul := LootHaul.new([_make_item("a"), _make_item("b"), _make_item("c")])
	assert_eq(haul.count_over(_party), 2)
	assert_false(haul.store(_party))
	assert_eq(haul.items.size(), 3)
	haul.toggle(0)
	haul.toggle(1)
	assert_true(haul.store(_party))
	assert_eq(_party.stash.size(), Constants.MAX_STASH_SLOTS)


func test_a_stash_over_its_limit_lets_the_party_go_with_nothing() -> void:
	_fill_stash(-2)
	var haul := LootHaul.new([_make_item("a")])
	assert_eq(haul.count_over(_party), 1)
	haul.toggle(0)
	assert_true(haul.store(_party))


func test_an_item_put_back_keeps_its_place_and_its_mark() -> void:
	var haul := LootHaul.new([_make_item("a"), _make_item("b"), _make_item("c")])
	haul.toggle(1)
	var item: ItemData = haul.items[1]
	var stays: bool = haul.take(1)
	assert_true(haul.list_left().is_empty())
	haul.put(item, 1, stays)
	assert_eq(haul.items[1], item)
	assert_eq(haul.list_left(), {1: true})
