extends Control
## One ingredient on the workbench: what will be melted, or a hollow picture of
## what is missing.

signal clicked()

const _RING := 4.0

var _lit: bool = false
var _tile: RecipeTile = null


func setup(item: ItemData, owned: bool, side: float) -> void:
	custom_minimum_size = Vector2(side, side)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if owned else Control.CURSOR_ARROW
	if _tile:
		remove_child(_tile)
		_tile.queue_free()
	_tile = RecipeTile.new(item, owned, side)
	_tile.show_behind_parent = true
	add_child(_tile)


func light(on: bool) -> void:
	if on != _lit:
		_lit = on
		queue_redraw()


func _draw() -> void:
	if _lit:
		draw_rect(Rect2(Vector2.ZERO, size).grow(-_RING / 2.0), DesignTokens.FLAME_SOFT, false, _RING)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit()
