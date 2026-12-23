extends PanelContainer
## A single grid cell in the stash showing an item's icon.

signal clicked(index: int)
signal hovered(item: ItemData, global_pos: Vector2)
signal exited()
signal use_requested(index: int)
signal discard_requested(index: int)

var item_data: ItemData
var index: int
var _is_returnable: bool = false


func _ready() -> void:
	_restore_base_style()


func _restore_base_style() -> void:
	var rarity: Enums.Rarity = item_data.rarity if item_data else Enums.Rarity.COMMON
	var style := StyleBoxFlat.new()
	style.bg_color = DesignTokens.CELL
	style.border_color = DesignTokens.on_dark(Constants.get_rarity_color(rarity))
	style.set_border_width_all(2)
	style.set_content_margin_all(5.0)
	add_theme_stylebox_override("panel", style)


func setup(item: ItemData, idx: int, is_returnable: bool = false) -> void:
	item_data = item
	index = idx
	_is_returnable = is_returnable
	$Icon.texture = item.icon
	tooltip_text = item.display_name
	_restore_base_style()
	if _is_returnable:
		self_modulate = Color(1.0, 0.9, 0.7)
	else:
		self_modulate = Color.WHITE


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit(index)
	if event is InputEventMouseMotion:
		hovered.emit(item_data, event.global_position)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		exited.emit()


func set_upgradeable_highlight(enabled: bool) -> void:
	if enabled:
		self_modulate = Color(0.5, 1.0, 0.5)
		add_theme_stylebox_override("panel", _create_upgradeable_style())
	else:
		if _is_returnable:
			self_modulate = Color(1.0, 0.9, 0.7)
		else:
			self_modulate = Color.WHITE
		_restore_base_style()


func set_ingredient_highlight(enabled: bool) -> void:
	if enabled:
		self_modulate = Color(0.5, 0.9, 1.0)
	else:
		if _is_returnable:
			self_modulate = Color(1.0, 0.9, 0.7)
		else:
			self_modulate = Color.WHITE


func _create_upgradeable_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = DesignTokens.CELL_VALID
	style.border_color = DesignTokens.BRASS_BRIGHT
	style.set_border_width_all(3)
	style.set_content_margin_all(4.0)
	return style
