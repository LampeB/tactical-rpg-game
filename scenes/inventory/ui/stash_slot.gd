extends PanelContainer
## One item of the stash.

signal clicked(index: int)
## Second click of a double click. When nothing listens it is a normal click.
signal double_clicked(index: int)
signal hovered(item: ItemData, global_pos: Vector2)
signal exited()
signal use_requested(index: int)

const _PADDING := 7.0
const _MARKED_EDGE := 4.0
const _PRICE_SIZE := 18
const _PRICE_HEIGHT := 21.0
const _LEFT_ALPHA := 0.5

var item_data: ItemData
var index: int
var _is_returnable: bool = false  ## sold a moment ago: a wide pale edge
var _upgradeable: bool = false
var _price: int = -1  ## -1: no price
var _affordable: bool = true
var _stays: bool = false


func _ready() -> void:
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())


func setup(item: ItemData, idx: int, is_returnable: bool = false) -> void:
	item_data = item
	index = idx
	tooltip_text = item.display_name
	_is_returnable = is_returnable
	queue_redraw()


func show_price(price: int, affordable: bool) -> void:
	_price = price
	_affordable = affordable
	queue_redraw()


## The party does not take it.
func show_left() -> void:
	_stays = true
	modulate.a = _LEFT_ALPHA
	queue_redraw()


func _draw() -> void:
	if item_data == null:
		return
	var tile := Rect2(Vector2.ZERO, size)
	if _upgradeable or _is_returnable:
		ItemArt.draw_tile(self, tile, DesignTokens.GAIN if _upgradeable else DesignTokens.FLAME_PALE)
		tile = tile.grow(-_MARKED_EDGE)
	if _upgradeable:
		ItemArt.draw_tile(self, tile, DesignTokens.CELL_VALID)
	else:
		ItemArt.draw_item_tile(self, tile, item_data)
	tile = Rect2(Vector2.ZERO, size)
	if _price < 0 and not _stays:
		ItemArt.draw_picture(self, item_data, tile.grow(-_PADDING))
		return
	var picture: Rect2 = tile.grow(-_PADDING)
	picture.size.y -= _PRICE_HEIGHT - _PADDING
	ItemArt.draw_picture(self, item_data, picture)
	if _stays:
		_draw_strip("left", DesignTokens.BONE)
	else:
		_draw_strip(str(_price), DesignTokens.FLAME_PALE if _affordable else DesignTokens.LOSS)


func _draw_strip(text: String, color: Color) -> void:
	var strip := Rect2(ItemArt.EDGE, size.y - _PRICE_HEIGHT - ItemArt.EDGE,
		size.x - 2 * ItemArt.EDGE, _PRICE_HEIGHT)
	draw_rect(strip, Color(DesignTokens.INK, 0.72))
	draw_string(CampKit.READING, strip.position + Vector2(0, _PRICE_HEIGHT - 5), text,
		HORIZONTAL_ALIGNMENT_CENTER, strip.size.x, _PRICE_SIZE, color)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		# With the left button held an item is being dragged: that turns it.
		if event.button_index == MOUSE_BUTTON_RIGHT \
				and not event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			use_requested.emit(index)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.double_click and double_clicked.has_connections():
				double_clicked.emit(index)
			else:
				clicked.emit(index)
	if event is InputEventMouseMotion:
		hovered.emit(item_data, event.global_position)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		exited.emit()


func set_upgradeable_highlight(enabled: bool) -> void:
	if enabled == _upgradeable:
		return
	_upgradeable = enabled
	queue_redraw()
