class_name RecipeTile
extends Control
## One ingredient of a spell recipe: an item, a gem, or a "?" when still to find.
## Lit when it is in place in the backpack, hollow otherwise.

const _OUTLINE := 3.0
const _MARGIN_RATIO := 0.08
const _MISSING_ALPHA := 0.4

var _item: ItemData = null
var _in_place: bool = false
var _picture := Control.new()


## `item` null: a gem still to find.
func _init(item: ItemData, in_place: bool, side: float) -> void:
	_item = item
	_in_place = in_place
	custom_minimum_size = Vector2(side, side)
	size = custom_minimum_size
	pivot_offset = size / 2.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.size = size
	_picture.modulate.a = 1.0 if in_place or item == null else _MISSING_ALPHA
	_picture.draw.connect(_draw_picture)
	add_child(_picture)


func _draw() -> void:
	var tile := Rect2(Vector2.ZERO, size)
	if _in_place and _item:
		ItemArt.draw_item_tile(self, tile, _item, minf(ItemArt.EDGE, size.x * _MARGIN_RATIO))
		return
	ItemArt.draw_tile(self, tile, Color(DesignTokens.BONE, 0.3))
	ItemArt.draw_tile(self, tile.grow(-_OUTLINE), DesignTokens.INK)


func _draw_picture() -> void:
	if _item:
		ItemArt.draw_picture(_picture, _item, Rect2(Vector2.ZERO, size).grow(-size.x * _MARGIN_RATIO))
		return
	_picture.draw_string(CampKit.READING, Vector2(0, size.y * 0.74), "?",
		HORIZONTAL_ALIGNMENT_CENTER, size.x, int(size.y * 0.7), DesignTokens.BONE_DIM)
