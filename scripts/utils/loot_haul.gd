class_name LootHaul
extends RefCounted
## What the party found (docs/loot-and-economy.md). Everything goes to the stash
## when they leave, except the items marked to be left there. In a dungeon it is laid
## down in the room instead.

var items: Array[ItemData] = []
## Same places as `items`: true for what stays behind.
var left: Array[bool] = []


## The rarest items first.
func _init(found: Array) -> void:
	items.assign(found)
	items.sort_custom(func(a: ItemData, b: ItemData) -> bool: return a.rarity > b.rarity)
	left.resize(items.size())


func put(item: ItemData, index: int = 0, stays: bool = false) -> void:
	var at: int = clampi(index, 0, items.size())
	items.insert(at, item)
	left.insert(at, stays)


## Takes the item away. Returns true if it was marked to be left.
func take(index: int) -> bool:
	items.remove_at(index)
	var stayed: bool = left[index]
	left.remove_at(index)
	return stayed


func toggle(index: int) -> void:
	left[index] = not left[index]


func count_kept() -> int:
	return left.count(false)


## Places in the list of what stays behind.
func list_left() -> Dictionary:
	var places: Dictionary = {}
	for i in range(left.size()):
		if left[i]:
			places[i] = true
	return places


## How many of the kept items the stash cannot take.
func count_over(party: Party) -> int:
	return maxi(0, count_kept() - maxi(0, Constants.MAX_STASH_SLOTS - party.stash.size()))


## Puts everything on the ground of the room, before what lies there already.
func lay_down(party: Party) -> void:
	var ground: Array = party.get_store()
	for i in range(items.size() - 1, -1, -1):
		ground.push_front(items[i])
	items.clear()
	left.clear()


## Moves what is kept to the stash. False, with nothing moved, when it is too much.
func store(party: Party) -> bool:
	if count_over(party) > 0:
		return false
	for i in range(items.size()):
		if not left[i]:
			party.add_to_stash(items[i])
	items.clear()
	left.clear()
	return true
