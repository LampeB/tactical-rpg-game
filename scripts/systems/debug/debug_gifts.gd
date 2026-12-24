class_name DebugGifts
extends RefCounted
## What the debug window (F1) gives: any item, in the stash (on the
## ground in a dungeon) or in a hero's backpack.


## Gives up to `count` copies of `item` and returns how many found room. The stash
## takes them when `hero_id` is empty. A quest item goes to its own pocket, always.
static func give_item(party: Party, item: ItemData, count: int, hero_id: String = "") -> int:
	if item.is_quest_item:
		party.add_quest_item(item.id, count)
		return count
	var given: int = 0
	while given < count:
		var fits: bool = party.add_to_store(item) if hero_id.is_empty() \
			else _put_in_backpack(party.grid_inventories.get(hero_id), item)
		if not fits:
			break
		given += 1
	return given


## Why the backpack of `hero_id` ("": the stash) takes no more of `item`.
static func explain_refusal(party: Party, item: ItemData, hero_id: String) -> String:
	if hero_id.is_empty():
		return "The stash is full"
	var inventory: GridInventory = party.grid_inventories.get(hero_id)
	return ItemPlacer.explain_refusal(inventory, item) if inventory else "This hero has no backpack"


## Items of `items` with `text` in their name or id, of this type and this rarity
## (-1: any), by name then rarity.
static func find_items(items: Array, text: String, type: int = -1, rarity: int = -1) -> Array[ItemData]:
	var found: Array[ItemData] = []
	for i in range(items.size()):
		var item: ItemData = items[i]
		if type >= 0 and item.item_type != type or rarity >= 0 and item.rarity != rarity:
			continue
		if text.is_empty() or item.display_name.containsn(text) or item.id.containsn(text):
			found.append(item)
	found.sort_custom(_comes_before)
	return found


static func _put_in_backpack(inventory: GridInventory, item: ItemData) -> bool:
	if inventory == null:
		return false
	var place: Dictionary = ItemPlacer.find_best(inventory, item)
	return not place.is_empty() \
		and inventory.place_item(item, place["pos"], place["rotation"]) != null


static func _comes_before(a: ItemData, b: ItemData) -> bool:
	var by_name: int = a.display_name.naturalnocasecmp_to(b.display_name)
	if by_name != 0:
		return by_name < 0
	return a.id < b.id if a.rarity == b.rarity else a.rarity < b.rarity
