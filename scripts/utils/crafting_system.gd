class_name CraftingSystem
extends RefCounted
## Stateless utility for crafting logic.
## Mirrors BackpackUpgradeSystem — all methods are static, no scene tree dependency.
## This is a class_name script; it CANNOT reference autoloads directly.
## Callers must pass party, story_flags, etc. as arguments.


## Returns true if the item satisfies the ingredient requirement:
## its ID starts with the ingredient's family AND its rarity >= the minimum.
static func item_matches(item: ItemData, ingredient: CraftingIngredient) -> bool:
	return item.id.begins_with(ingredient.item_family) \
		and int(item.rarity) >= int(ingredient.min_rarity)


## Returns true if the recipe is visible / unlocked.
## If the recipe has no unlock_flag it is always unlocked.
## Otherwise the flag must be present (truthy) in story_flags.
static func is_recipe_unlocked(recipe: CraftingRecipeData, story_flags: Dictionary) -> bool:
	return recipe.unlock_flag.is_empty() or story_flags.get(recipe.unlock_flag, false) == true


## An item to melt, and where it is: in a backpack (`placed`), else in the store (the
## stash, or the ground of the room in a dungeon).
class Pick:
	var item: ItemData
	var placed: GridInventory.PlacedItem = null
	var character_id: String = ""

	func is_same_as(other: Pick) -> bool:
		return other != null and is_same(item, other.item) and placed == other.placed


## One entry per item the recipe takes: an ingredient asked twice is there twice.
static func list_slots(recipe: CraftingRecipeData) -> Array[CraftingIngredient]:
	var slots: Array[CraftingIngredient] = []
	for ingredient in recipe.ingredients:
		for _i in range(ingredient.quantity):
			slots.append(ingredient)
	return slots


## Everything the party can put in this slot, best first: the store before what
## the heroes wear, `character_id` before the others, then the lowest rarity.
static func list_picks(ingredient: CraftingIngredient, party: Party,
		character_id: String = "") -> Array[Pick]:
	var picks: Array[Pick] = []
	var spare: Array[Pick] = []
	for item in party.get_store():
		if item_matches(item, ingredient):
			spare.append(_make_pick(item))
	picks.append_array(_sorted_by_rarity(spare))
	var heroes: Array = party.grid_inventories.keys()
	if character_id in heroes:
		heroes.erase(character_id)
		heroes.push_front(character_id)
	for i in range(heroes.size()):
		var worn: Array[Pick] = []
		var inventory: GridInventory = party.grid_inventories[heroes[i]]
		for placed in inventory.get_all_placed_items():
			if item_matches(placed.item_data, ingredient):
				worn.append(_make_pick(placed.item_data, placed, heroes[i]))
		picks.append_array(_sorted_by_rarity(worn))
	return picks


## What each slot of the recipe takes, null where nothing fits. `wanted` (slot ->
## Pick) goes first, while the party still has it. Slots are filled in order: a
## recipe asking for one family at two rarities must list the rarer one first.
static func pick_ingredients(recipe: CraftingRecipeData, party: Party,
		character_id: String = "", wanted: Dictionary = {}) -> Array[Pick]:
	var slots: Array[CraftingIngredient] = list_slots(recipe)
	var picks: Array[Pick] = []
	picks.resize(slots.size())
	var taken: Array[Pick] = []
	for slot in wanted:
		_fill(picks, taken, slot, _find_wanted(wanted[slot], list_free(slots[slot], party, character_id, taken)))
	for slot in range(slots.size()):
		if picks[slot] == null:
			var free: Array[Pick] = list_free(slots[slot], party, character_id, taken)
			_fill(picks, taken, slot, free[0] if not free.is_empty() else null)
	return picks


## list_picks() without what `taken` already uses.
static func list_free(ingredient: CraftingIngredient, party: Party, character_id: String,
		taken: Array[Pick]) -> Array[Pick]:
	var free: Array[Pick] = list_picks(ingredient, party, character_id)
	for used in taken:
		for i in range(free.size()):
			if free[i].is_same_as(used):
				free.remove_at(i)  # one only: equal items can share the same data
				break
	return free


## Returns true if the party owns enough matching items (across all grids + store)
## to satisfy every ingredient in the recipe.
static func can_craft(recipe: CraftingRecipeData, party: Party) -> bool:
	return not null in pick_ingredients(recipe, party)


## Takes the picked items away from the party. Returns the heroes whose backpack
## changed, so that the caller can tell.
static func consume(picks: Array[Pick], party: Party) -> Array[String]:
	var changed: Array[String] = []
	for pick in picks:
		if pick.placed == null:
			party.remove_from_store(pick.item)
			continue
		var inventory: GridInventory = party.grid_inventories[pick.character_id]
		inventory.remove_item(pick.placed)
		if not pick.character_id in changed:
			changed.append(pick.character_id)
	return changed


static func _make_pick(item: ItemData, placed: GridInventory.PlacedItem = null,
		character_id: String = "") -> Pick:
	var pick := Pick.new()
	pick.item = item
	pick.placed = placed
	pick.character_id = character_id
	return pick


## Lowest rarity first, in the same order otherwise.
static func _sorted_by_rarity(picks: Array[Pick]) -> Array[Pick]:
	var sorted: Array[Pick] = []
	for pick in picks:
		var at: int = sorted.size()
		while at > 0 and sorted[at - 1].item.rarity > pick.item.rarity:
			at -= 1
		sorted.insert(at, pick)
	return sorted


static func _find_wanted(wanted: Pick, free: Array[Pick]) -> Pick:
	for pick in free:
		if pick.is_same_as(wanted):
			return pick
	return null


static func _fill(picks: Array[Pick], taken: Array[Pick], slot: int, pick: Pick) -> void:
	picks[slot] = pick
	if pick:
		taken.append(pick)
