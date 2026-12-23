class_name ItemPlacer
extends RefCounted
## Finds where an item fits best in a backpack (double click in the inventory).

## A link with a gem counts more than any number of touching cells.
const _LINK_SCORE := 100

const _SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]


## Returns {"pos": Vector2i, "rotation": int}, or {} when the item fits nowhere.
## The most links between weapons and gems first, then the snuggest corner, so
## that the free cells stay together.
static func find_best(inventory: GridInventory, item: ItemData) -> Dictionary:
	var best: Dictionary = {}
	var best_score: int = -1
	var seen_shapes: Array = []
	for rotation in range(4):
		var shape: Array[Vector2i] = item.shape.get_rotated_cells(rotation)
		# A gem's reach turns with it: every rotation counts.
		if item.item_type != Enums.ItemType.MODIFIER:
			if shape in seen_shapes:
				continue
			seen_shapes.append(shape)
		for cell in inventory.grid_template.get_active_cells():
			var pos: Vector2i = cell - shape[0]
			if not inventory.can_place(item, pos, rotation):
				continue
			var score: int = _score(inventory, item, pos, rotation)
			if score > best_score:
				best_score = score
				best = {"pos": pos, "rotation": rotation}
	return best


## Why find_best() found nothing: worn slots, or no free cells of that shape.
static func explain_refusal(inventory: GridInventory, item: ItemData) -> String:
	for rotation in range(4):
		var shape: Array[Vector2i] = item.shape.get_rotated_cells(rotation)
		for cell in inventory.grid_template.get_active_cells():
			var pos: Vector2i = cell - shape[0]
			if _is_free(inventory, shape, pos):
				return inventory.get_placement_failure_reason(item, pos, rotation)
	return "No room for it in the backpack"


static func _is_free(inventory: GridInventory, shape: Array[Vector2i], pos: Vector2i) -> bool:
	for offset in shape:
		var cell: Vector2i = pos + offset
		if not inventory.grid_template.is_cell_active(cell) or inventory.get_item_at(cell):
			return false
	return true


static func _score(inventory: GridInventory, item: ItemData, pos: Vector2i, rotation: int) -> int:
	var placed := GridInventory.PlacedItem.new()
	placed.item_data = item
	placed.grid_position = pos
	placed.rotation = rotation
	var links: int = inventory.get_modifiers_affecting(placed).size() \
		+ inventory.get_tools_affected_by(placed).size()
	var cells: Array[Vector2i] = placed.get_occupied_cells()
	var touching: int = 0
	for cell in cells:
		for side in _SIDES:
			var next: Vector2i = cell + side
			if not next in cells and (not inventory.grid_template.is_cell_active(next)
					or inventory.get_item_at(next)):
				touching += 1
	return links * _LINK_SCORE + touching
