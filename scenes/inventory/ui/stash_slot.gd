extends PanelContainer
## One item of the stash.

signal clicked(index: int)
## Second click of a double click. When nothing listens it is a normal click.
signal double_clicked(index: int)
signal hovered(item: ItemData, global_pos: Vector2)
signal exited()
signal use_requested(index: int)
signal discard_requested(index: int)

const _PADDING := 7.0
const _EDGE := 2.0
const _RETURNABLE_TINT := Color(1.0, 0.9, 0.7)

var item_data: ItemData
var index: int
var _is_returnable: bool = false
var _upgradeable: bool = false


func _ready() -> void:
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())


func setup(item: ItemData, idx: int, is_returnable: bool = false) -> void:
	item_data = item
	index = idx
	_is_returnable = is_returnable
	tooltip_text = item.display_name
	self_modulate = _resting_tint()
	queue_redraw()


func _draw() -> void:
	if item_data == null:
		return
	var tile := Rect2(Vector2.ZERO, size)
	ItemArt.draw_tile(self, tile,
		DesignTokens.GAIN if _upgradeable else ItemArt.edge(item_data))
	ItemArt.draw_tile(self, tile.grow(-_EDGE * (2.0 if _upgradeable else 1.0)),
		DesignTokens.CELL_VALID if _upgradeable else ItemArt.fill(item_data))
	ItemArt.draw_picture(self, item_data, tile.grow(-_PADDING))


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


func set_ingredient_highlight(enabled: bool) -> void:
	self_modulate = Color(0.5, 0.9, 1.0) if enabled else _resting_tint()


func _resting_tint() -> Color:
	return _RETURNABLE_TINT if _is_returnable else Color.WHITE
