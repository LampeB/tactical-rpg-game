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
	CellState.INACTIVE: [DesignTokens.CELL_CLOSED, DesignTokens.CELL_CLOSED_LINE],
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


func _ready() -> void:
	var side := Vector2.ONE * Constants.GRID_CELL_SIZE
	custom_minimum_size = side
	size = side


func _draw() -> void:
	var tile := Rect2(Vector2.ONE, size - Vector2(2.0, 2.0))
	ItemArt.draw_tile(self, tile, _border)
	ItemArt.draw_tile(self, tile.grow(-1.5), _fill)


func setup(pos: Vector2i) -> void:
	grid_position = pos
	set_state(CellState.EMPTY)


func set_state(new_state: CellState) -> void:
	if new_state == cell_state and is_node_ready():
		return
	cell_state = new_state
	var colors: Array = STATE_COLORS.get(new_state, STATE_COLORS[CellState.EMPTY])
	_fill = colors[0]
	_border = colors[1]
	queue_redraw()
