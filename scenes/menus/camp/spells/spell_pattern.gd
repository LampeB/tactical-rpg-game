extends Control
## Where the item and the gems of an assembled spell lie in the backpack.

const _GridItem := preload("res://scenes/inventory/ui/grid_item.gd")
const _MAX_CELL := 62.0
const _GAP := 3.0

var _cells: Array[Vector2i] = []  ## active cells around them, from the top left
var _cell: int = 0


## Draws `assembly` as large as `room` allows.
func setup(assembly: SpellBook.Assembly, inventory: GridInventory, room: Vector2) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var parts: Array[GridInventory.PlacedItem] = [assembly.item]
	parts.append_array(assembly.gems)
	var area := Rect2i(assembly.item.get_occupied_cells()[0], Vector2i.ONE)
	for part in parts:
		for cell in part.get_occupied_cells():
			area = area.merge(Rect2i(cell, Vector2i.ONE))
	_cell = int(minf(_MAX_CELL, minf(room.x / area.size.x, room.y / area.size.y)))
	custom_minimum_size = Vector2(area.size * _cell)
	size = custom_minimum_size
	for x in range(area.size.x):
		for y in range(area.size.y):
			if inventory.grid_template.is_cell_active(area.position + Vector2i(x, y)):
				_cells.append(Vector2i(x, y))
	for part in parts:
		_add_part(part, area.position)


func _add_part(part: GridInventory.PlacedItem, origin: Vector2i) -> void:
	var cells: Array[Vector2i] = part.get_occupied_cells()
	var corner: Vector2i = cells[0]
	for cell in cells:
		corner = corner.min(cell)
	var local: Array[Vector2i] = []
	for cell in cells:
		local.append(cell - corner)
	var visual := _GridItem.new()
	visual.setup(part, local, _cell)
	visual.position = Vector2((corner - origin) * _cell)
	add_child(visual)


func _draw() -> void:
	for cell in _cells:
		draw_rect(Rect2(Vector2(cell * _cell), Vector2.ONE * (_cell - _GAP)), DesignTokens.CELL)
