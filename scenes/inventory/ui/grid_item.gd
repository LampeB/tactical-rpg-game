extends Control
## One item placed on the grid: its tile over the cells it takes, and its picture.

const _GAP := 2.0
const _HOT_SCALE := 1.08

var _item: ItemData
var _turns: int = 0
var _cells: Array[Vector2i] = []  ## relative to the top left of the item
var _cell_size: float = 1.0
var _tween: Tween = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## `cells` are relative to the item's top left cell.
func setup(placed: GridInventory.PlacedItem, cells: Array[Vector2i], cell_size: int) -> void:
	_item = placed.item_data
	_turns = placed.rotation
	_cells = cells
	_cell_size = cell_size
	var extent := Vector2i.ZERO
	for cell in cells:
		extent = extent.max(cell + Vector2i.ONE)
	size = Vector2(extent) * _cell_size
	pivot_offset = size / 2.0
	queue_redraw()


## Lifts the item under the cursor above its neighbours.
func set_hot(hot: bool) -> void:
	z_index = 1 if hot else 0
	_animate_scale(_HOT_SCALE if hot else 1.0, 0.15)


## Falls in place, `delay` seconds from now, up to `resting_alpha`.
func drop_in(delay: float, resting_alpha: float) -> void:
	scale = Vector2.ONE * 1.9
	modulate.a = 0.0
	_animate_scale(1.0, 0.22, delay)
	create_tween().tween_property(self, "modulate:a", resting_alpha, 0.12).set_delay(delay)


func _animate_scale(to: float, time: float, delay: float = 0.0) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector2.ONE * to, time).set_delay(delay)


func _draw() -> void:
	if _item == null:
		return
	var room := Rect2(Vector2.ZERO, size)
	if _cells.size() * _cell_size * _cell_size >= size.x * size.y - 1.0:
		var tile := Rect2(Vector2.ONE * _GAP, size - Vector2.ONE * _GAP * 2.0)
		ItemArt.draw_item_tile(self, tile, _item)
	else:
		_draw_cells()
		if not ItemArt.has_picture(_item):
			room = _longest_row()
	ItemArt.draw_picture(self, _item, room.grow(-_cell_size * 0.1), _turns)


## Where a name fits on an item that is not a rectangle.
func _longest_row() -> Rect2:
	var longest := Rect2()
	for cell in _cells:
		var length: int = 1
		while _cells.has(cell + Vector2i(length, 0)):
			length += 1
		if length * _cell_size > longest.size.x:
			longest = Rect2(Vector2(cell) * _cell_size, Vector2(length, 1) * _cell_size)
	return longest


## Items that are not a rectangle: one tile per cell, joined to its neighbours.
func _draw_cells() -> void:
	for pass_index in range(3):  # outline, night, glow
		var inset: float = _GAP + ItemArt.EDGE * mini(pass_index, 1)
		var color: Color = ItemArt.edge(_item) if pass_index == 0 else ItemArt.TILE_NIGHT
		for cell in _cells:
			var from: Vector2 = Vector2(cell) * _cell_size
			var to: Vector2 = from + Vector2.ONE * _cell_size
			from.x += 0.0 if _cells.has(cell + Vector2i.LEFT) else inset
			from.y += 0.0 if _cells.has(cell + Vector2i.UP) else inset
			to.x -= 0.0 if _cells.has(cell + Vector2i.RIGHT) else inset
			to.y -= 0.0 if _cells.has(cell + Vector2i.DOWN) else inset
			if pass_index == 2:
				ItemArt.draw_glow(self, Rect2(from, to - from), Rect2(Vector2.ZERO, size), _item)
			else:
				draw_rect(Rect2(from, to - from), color)
