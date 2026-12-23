extends Control
## A single inventory grid cell. Draws itself via _draw() — no sprite dependency.

enum CellState {
	EMPTY,
	INACTIVE,
	OCCUPIED,
	VALID_DROP,
	INVALID_DROP,
	MODIFIER_HIGHLIGHT,
	MODIFIER_REACH,
	UPGRADEABLE,
	PURCHASABLE,
	SWAP_DROP,
	INGREDIENT_MATCH,
}

## state: [fill, outline]
const STATE_COLORS := {
	CellState.EMPTY: [DesignTokens.CELL, DesignTokens.CELL_LINE],
	CellState.INACTIVE: [DesignTokens.CELL_LOCKED, DesignTokens.CELL_LOCKED_LINE],
	CellState.OCCUPIED: [DesignTokens.CELL, DesignTokens.CELL_LINE],
	CellState.VALID_DROP: [DesignTokens.CELL_VALID, DesignTokens.MOSS],
	CellState.INVALID_DROP: [DesignTokens.CELL_INVALID, DesignTokens.EMBER],
	CellState.MODIFIER_HIGHLIGHT: [DesignTokens.CELL_GOLD, DesignTokens.BRASS],
	CellState.MODIFIER_REACH: [DesignTokens.CELL_REACH, DesignTokens.INDIGO],
	CellState.UPGRADEABLE: [DesignTokens.CELL_VALID, DesignTokens.MOSS],
	CellState.PURCHASABLE: [DesignTokens.CELL_GOLD, DesignTokens.BRASS],
	CellState.SWAP_DROP: [DesignTokens.CELL_GOLD, DesignTokens.BRASS_BRIGHT],
	CellState.INGREDIENT_MATCH: [DesignTokens.CELL_INGREDIENT, DesignTokens.INDIGO],
}

var grid_position: Vector2i
var cell_state: CellState = CellState.EMPTY

var _fill: Color = DesignTokens.CELL
var _border: Color = DesignTokens.CELL_LINE

var _glow_overlay: PanelContainer
var _glow_style: StyleBoxFlat
var _glow_tween: Tween


func _ready() -> void:
	var sz := Vector2(Constants.GRID_CELL_SIZE, Constants.GRID_CELL_SIZE)
	custom_minimum_size = sz
	size = sz

	_glow_style = StyleBoxFlat.new()
	_glow_style.bg_color = Color.TRANSPARENT
	_glow_style.border_color = DesignTokens.BRASS_BRIGHT
	_glow_style.set_border_width_all(2)
	_glow_style.set_corner_radius_all(1)

	_glow_overlay = PanelContainer.new()
	_glow_overlay.name = "GlowOverlay"
	_glow_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glow_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow_overlay.add_theme_stylebox_override("panel", _glow_style)
	_glow_overlay.visible = false
	add_child(_glow_overlay)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), _border)
	draw_rect(Rect2(Vector2.ONE, size - Vector2(2.0, 2.0)), _fill)


func setup(pos: Vector2i) -> void:
	grid_position = pos
	set_state(CellState.EMPTY)


func set_state(new_state: CellState) -> void:
	cell_state = new_state
	var colors: Array = STATE_COLORS.get(new_state, STATE_COLORS[CellState.EMPTY])
	_fill = colors[0]
	_border = colors[1]
	queue_redraw()


func set_rarity_tint(_color: Color) -> void:
	pass  # Item visuals cover cells; tinting cells is no longer used.


func set_glow(enabled: bool) -> void:
	if not _glow_overlay:
		return
	if enabled:
		_glow_overlay.visible = true
		if _glow_tween:
			_glow_tween.kill()
		_glow_tween = create_tween().set_loops()
		_glow_tween.tween_property(_glow_style, "border_color", DesignTokens.BRASS_BRIGHT, 0.5)
		_glow_tween.tween_property(_glow_style, "border_color", DesignTokens.EDGE, 0.5)
	else:
		_glow_overlay.visible = false
		if _glow_tween:
			_glow_tween.kill()
			_glow_tween = null
