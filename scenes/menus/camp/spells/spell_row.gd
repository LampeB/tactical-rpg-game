extends Control
## One spell in the list of the Spells page: name, cost, recipe.

signal pointed()

const HEIGHT := 78.0
const _WIDTH := 750.0
const _NAME_SIZE := 38
const _NAME_AT := 22.0
const _NAME_ROOM := 300.0
const NAMES_END := _NAME_AT + _NAME_ROOM
const _COST_AT := 340.0
const _TILES_AT := 418.0
const _TILE := 50.0
const _TILE_STEP := 55.0
const _RESTING_ALPHA := 0.6

var _brush := CubeBrush.new()
var _line := Control.new()  ## all that is drawn, moved along the curve


func _init() -> void:
	set_notify_transform(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED or what == NOTIFICATION_READY:
		_line.position.x = CampKit.curve_of(self)


## `entry`: see spells_page.gd.
func setup(entry: Dictionary, accent: Color) -> void:
	custom_minimum_size = Vector2(_WIDTH, HEIGHT)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_filter = Control.MOUSE_FILTER_PASS  # the wheel scrolls the list
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_line)
	var plate := ColorRect.new()
	plate.color = Color(DesignTokens.INK, 0.72)
	plate.size = custom_minimum_size
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.add_child(plate)
	_brush.step = 11.0
	_brush.color = accent
	_brush.size = Vector2(_WIDTH - 24, HEIGHT)
	_line.add_child(_brush)
	var words := Control.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.modulate.a = 1.0 if entry["ready"] else _RESTING_ALPHA
	_line.add_child(words)
	var spell: Label = CampKit.fitted_title(entry["title"], Vector2(_NAME_ROOM, HEIGHT), _NAME_SIZE)
	spell.position.x = _NAME_AT
	spell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	words.add_child(spell)
	var cost: Label = CampKit.label(entry["cost"], 23)
	cost.position = Vector2(_COST_AT, 24)
	words.add_child(cost)
	if entry["new"]:
		var mark: Label = CampKit.title("New", 24, DesignTokens.FLAME_PALE)
		mark.position = Vector2(_NAME_AT, -6)
		_line.add_child(mark)
	var tiles: Array = entry["tiles"]
	for i in range(tiles.size()):
		var tile := RecipeTile.new(tiles[i]["item"], tiles[i]["in_place"], _TILE)
		tile.position = Vector2(_TILES_AT + i * _TILE_STEP, (HEIGHT - _TILE) / 2.0)
		_line.add_child(tile)


func select(on: bool) -> void:
	if on:
		_brush.paint()
	else:
		_brush.wipe()


## The list also moves under a cursor at rest: only a real movement points.
func _gui_input(event: InputEvent) -> void:
	var moved: bool = event is InputEventMouseMotion and event.relative != Vector2.ZERO
	var clicked: bool = event is InputEventMouseButton and event.pressed \
		and event.button_index == MOUSE_BUTTON_LEFT
	if moved or clicked:
		pointed.emit()
