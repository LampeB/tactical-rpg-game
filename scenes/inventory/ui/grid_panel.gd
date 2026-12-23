extends Control
## Renders a character's inventory grid and handles mouse interaction.
## Supports hover feedback (grey out, glow, stars) and drag placement preview.

signal cell_clicked(grid_pos: Vector2i, button: int)
signal cell_pressed(grid_pos: Vector2i, button: int)
signal cell_released(grid_pos: Vector2i, button: int)
signal cell_hovered(grid_pos: Vector2i)
signal cell_exited()
## Second click of a double click. When nothing listens it is a normal press.
signal cell_double_clicked(grid_pos: Vector2i)

const CELL_SIZE_MIN: int = Constants.GRID_CELL_SIZE
const GridCellScene: PackedScene = preload("res://scenes/inventory/ui/grid_cell.tscn")
const _GridItem := preload("res://scenes/inventory/ui/grid_item.gd")
const _CELLS_SHADER: Shader = preload("res://scenes/inventory/ui/grid_cells.gdshader")
const _DIMMED := Color(0.5, 0.45, 0.45, 0.3)
const _BACKING_MARGIN := 9.0
const _WAVE_TIME := 0.45

## Largest cell, in px; the grid shrinks to its container below that.
@export var max_cell_size: int = 45

## Control whose size bounds the grid; the closest sized parent when null.
## Needed inside a container: that one grows with the grid, so it never limits it.
var space_source: Control = null

var cell_size: int = CELL_SIZE_MIN
var last_failure_reason: String = ""

var _grid_inventory: GridInventory
## Called with an ItemData: false dims the item. See set_filter().
var _filter := Callable()
var _wave_tween: Tween = null
var _cells_material := ShaderMaterial.new()
var _cells: Dictionary = {}          ## Vector2i -> GridCell
var _item_visuals: Dictionary = {}   ## PlacedItem -> Control (container)
var _star_overlays: Array = []
var _glow_overlays: Array = []  ## PanelContainers on overlay layer for visible glow
var _hover_reach_cells: Array[Vector2i] = []
var _preview_modified_cells: Array[Vector2i] = []
var _preview_glowed_cells: Array[Vector2i] = []
var _last_hovered_cell: Vector2i = Vector2i(-1, -1)
var _last_purchasable_cell: Vector2i = Vector2i(-1, -1)
var _grid_origin: Vector2i = Vector2i.ZERO
var _grid_width_cells: int = 0
var _grid_height_cells: int = 0

@onready var _cells_layer: Control = $CellsLayer
@onready var _items_layer: Control = $ItemsLayer
@onready var _overlay_layer: Control = $OverlayLayer


func _ready() -> void:
	mouse_exited.connect(_on_mouse_exited)
	_cells_material.shader = _CELLS_SHADER


## Night behind the cells, one step wider than them.
func _draw() -> void:
	var margin := Vector2.ONE * _BACKING_MARGIN
	for cell: Vector2i in _cells:
		draw_rect(Rect2(_cell_position(cell) - margin,
			Vector2.ONE * cell_size + margin * 2.0), DesignTokens.GRID_BACKING)


## Dims the items for which `filter` returns false; an empty Callable shows all.
func set_filter(filter: Callable) -> void:
	_filter = filter
	clear_hover_feedback()


## The cells spread from the middle and the items fall in, one after the other.
func play_entrance() -> void:
	await get_tree().process_frame  # the cell size is settled one frame later
	if not is_inside_tree():
		return
	var middle: Vector2 = get_global_transform().origin + size / 2.0
	_cells_material.set_shader_parameter("wave_from", middle)
	if _wave_tween:
		_wave_tween.kill()
	_wave_tween = create_tween()
	var tween: Tween = _wave_tween
	tween.tween_method(_set_wave, 0.0, size.length() * 0.5 + 200.0, _WAVE_TIME)
	tween.tween_callback(_set_wave.bind(10000.0))
	var reach: float = maxf(size.length() * 0.5, 1.0)
	for placed in _item_visuals:
		var visual: Control = _item_visuals[placed]
		var away: float = (visual.position + visual.size / 2.0).distance_to(size / 2.0)
		visual.drop_in(0.1 + 0.3 * away / reach, _resting_tint(placed).a)


## Middle of a placed item, on the screen.
func get_item_center(placed: GridInventory.PlacedItem) -> Vector2:
	if not _item_visuals.has(placed):
		return get_global_rect().get_center()
	return _item_visuals[placed].get_global_rect().get_center()


func _set_wave(front: float) -> void:
	_cells_material.set_shader_parameter("wave", front)


# ---------------------------------------------------------------------------
# Setup & Refresh
# ---------------------------------------------------------------------------

func setup(grid_inventory: GridInventory) -> void:
	_grid_inventory = grid_inventory
	_build_cells()
	refresh()


func refresh() -> void:
	if not _grid_inventory:
		return
	_last_purchasable_cell = Vector2i(-1, -1)
	_last_hovered_cell = Vector2i(-1, -1)
	# Reset all cell states
	for pos: Vector2i in _cells:
		var cell_node: Control = _cells[pos]
		if _grid_inventory.grid_template.is_cell_active(pos):
			cell_node.set_state(cell_node.CellState.EMPTY)
		else:
			cell_node.set_state(cell_node.CellState.INACTIVE)
	# Mark occupied cells
	for i in range(_grid_inventory.get_all_placed_items().size()):
		var placed: GridInventory.PlacedItem = _grid_inventory.get_all_placed_items()[i]
		for cell in placed.get_occupied_cells():
			if _cells.has(cell):
				_cells[cell].set_state(_cells[cell].CellState.OCCUPIED)
	_update_item_visuals()


func get_grid_inventory() -> GridInventory:
	return _grid_inventory


# ---------------------------------------------------------------------------
# Placement Preview (used during drag)
# ---------------------------------------------------------------------------

func show_placement_preview(item_data: ItemData, grid_pos: Vector2i, rotation: int) -> void:
	clear_placement_preview()
	if not _grid_inventory:
		return
	var shape_cells: Array[Vector2i] = item_data.shape.get_rotated_cells(rotation)
	var can_place: bool = _grid_inventory.can_place(item_data, grid_pos, rotation)

	# Detect displacement possibility
	var is_swap: bool = false
	if not can_place:
		var blockers: Array = _grid_inventory.get_blocking_items(item_data, grid_pos, rotation)
		if blockers.size() >= 1:
			# Test if removing all blockers would allow placement
			is_swap = true
			last_failure_reason = ""
		else:
			last_failure_reason = _grid_inventory.get_placement_failure_reason(item_data, grid_pos, rotation)
	else:
		last_failure_reason = ""

	# Show modifier reach if this is a modifier
	if item_data.item_type == Enums.ItemType.MODIFIER:
		_show_modifier_reach_preview(shape_cells, grid_pos, item_data, rotation)

	# Check modifier connections at preview position
	var affected_tools: Array = []
	var affecting_modifiers: Array = []
	if can_place or is_swap:
		var temp_placed: GridInventory.PlacedItem = GridInventory.PlacedItem.new()
		temp_placed.item_data = item_data
		temp_placed.grid_position = grid_pos
		temp_placed.rotation = rotation
		if item_data.item_type == Enums.ItemType.MODIFIER:
			affected_tools = _grid_inventory.get_tools_affected_by(temp_placed)
		if item_data.item_type == Enums.ItemType.ACTIVE_TOOL:
			affecting_modifiers = _grid_inventory.get_modifiers_affecting(temp_placed)

	# Color cells based on placement validity
	for cell_offset in shape_cells:
		var target: Vector2i = grid_pos + cell_offset
		if _cells.has(target):
			if can_place:
				_cells[target].set_state(_cells[target].CellState.VALID_DROP)
			elif is_swap:
				_cells[target].set_state(_cells[target].CellState.SWAP_DROP)
			else:
				_cells[target].set_state(_cells[target].CellState.INVALID_DROP)
			_preview_modified_cells.append(target)

	# Dragging a MODIFIER: stars on reach cells (no glow — glow is for hover only)
	if item_data.item_type == Enums.ItemType.MODIFIER and (can_place or is_swap):
		var mod_shape: Array[Vector2i] = item_data.shape.get_rotated_cells(rotation)
		var reach_pattern: Array[Vector2i] = item_data.get_reach_cells(rotation)

		# Collect all reach cells
		var all_reach_cells: Array[Vector2i] = []
		var mod_placed_cells: Array[Vector2i] = []
		for sc in mod_shape:
			mod_placed_cells.append(grid_pos + sc)
		for mc in mod_placed_cells:
			for offset in reach_pattern:
				var target: Vector2i = mc + offset
				if _cells.has(target) and not mod_placed_cells.has(target) and not all_reach_cells.has(target):
					all_reach_cells.append(target)

		# Find which reach cells hit actual weapons (ACTIVE_TOOL only, not armor)
		var reached_weapon_map: Dictionary = {}  # cell → true (yellow) / false (white)
		for tool_item in affected_tools:
			if tool_item.item_data.item_type != Enums.ItemType.ACTIVE_TOOL:
				continue
			var tool_cells: Array[Vector2i] = tool_item.get_occupied_cells()
			var first_hit: bool = true
			for rc in all_reach_cells:
				if tool_cells.has(rc):
					if first_hit:
						reached_weapon_map[rc] = true
						first_hit = false
					elif not reached_weapon_map.has(rc):
						reached_weapon_map[rc] = false

		# Stars on all reach cells
		for rc in all_reach_cells:
			if not _preview_modified_cells.has(rc):
				_cells[rc].set_state(_cells[rc].CellState.MODIFIER_REACH)
				_preview_modified_cells.append(rc)
			if reached_weapon_map.has(rc):
				if reached_weapon_map[rc]:
					_add_star_at_cell(rc, DesignTokens.BRASS_BRIGHT)
				else:
					_add_star_at_cell(rc, DesignTokens.TEXT_DIM)
			else:
				_add_star_at_cell(rc, Color(DesignTokens.TEXT_DIM, 0.4))

	# Dragging a WEAPON (ACTIVE_TOOL only): glow on modifier ITEMS that would affect it
	if not affecting_modifiers.is_empty() and (can_place or is_swap) and item_data.item_type == Enums.ItemType.ACTIVE_TOOL:
		for mod in affecting_modifiers:
			_add_glow_for_item(mod.get_occupied_cells())


func clear_placement_preview() -> void:
	# Restore only cells we modified (no full refresh)
	for pos in _preview_modified_cells:
		_restore_cell_state(pos)
	_preview_modified_cells.clear()
	_preview_glowed_cells.clear()
	_clear_glow_overlays()
	_clear_star_overlays()
	_clear_hover_reach_cells()
	last_failure_reason = ""


# ---------------------------------------------------------------------------
# Hover Feedback
# ---------------------------------------------------------------------------

func show_hover_feedback(placed: GridInventory.PlacedItem) -> void:
	## Unified hover: grey other items, show glow/stars for modifier connections.
	clear_hover_feedback()
	if not _grid_inventory or not placed:
		return

	# Build set of connected items (stay bright)
	var bright_items: Dictionary = {placed: true}
	var modifiers: Array = []
	var tools: Array = []

	if placed.item_data.item_type == Enums.ItemType.ACTIVE_TOOL:
		modifiers = _grid_inventory.get_modifiers_affecting(placed)
		for mod in modifiers:
			bright_items[mod] = true
	if placed.item_data.item_type == Enums.ItemType.MODIFIER:
		tools = _grid_inventory.get_tools_affected_by(placed)
		for tool_item in tools:
			if tool_item.item_data.item_type == Enums.ItemType.ACTIVE_TOOL:
				bright_items[tool_item] = true
				_add_link(placed, tool_item)

	# Grey out other items (never grey empty cells)
	for placed_key in _item_visuals:
		var container: Control = _item_visuals[placed_key]
		if bright_items.has(placed_key):
			container.modulate = Color.WHITE
		else:
			container.modulate = _DIMMED
	if _item_visuals.has(placed):
		_item_visuals[placed].set_hot(true)

	# Weapon (ACTIVE_TOOL) hovered: glow on affecting modifiers
	if placed.item_data.item_type == Enums.ItemType.ACTIVE_TOOL and not modifiers.is_empty():
		for mod in modifiers:
			_add_glow_for_item(mod.get_occupied_cells())
			_add_link(placed, mod)

	# Modifier hovered: show reach area with stars, yellow on weapon cells reached
	if placed.item_data.item_type == Enums.ItemType.MODIFIER:
		var placed_cells: Array[Vector2i] = placed.get_occupied_cells()
		var reach_pattern: Array[Vector2i] = placed.item_data.get_reach_cells(placed.rotation)

		# Collect all reach cells and which weapon cells are hit
		var all_reach_cells: Array[Vector2i] = []
		var reached_weapon_cells: Dictionary = {}  # cell → true (yellow star targets)
		for mc in placed_cells:
			for offset in reach_pattern:
				var target: Vector2i = mc + offset
				if _cells.has(target) and not placed_cells.has(target):
					if not all_reach_cells.has(target):
						all_reach_cells.append(target)

		# Find which reach cells hit actual weapons (ACTIVE_TOOL only)
		for tool_item in tools:
			if tool_item.item_data.item_type != Enums.ItemType.ACTIVE_TOOL:
				continue
			var tool_cells: Array[Vector2i] = tool_item.get_occupied_cells()
			var first_hit: bool = true
			for rc in all_reach_cells:
				if tool_cells.has(rc):
					if first_hit:
						reached_weapon_cells[rc] = true  # yellow
						first_hit = false
					else:
						if not reached_weapon_cells.has(rc):
							reached_weapon_cells[rc] = false  # white

		# Show reach area + stars
		for rc in all_reach_cells:
			_cells[rc].set_state(_cells[rc].CellState.MODIFIER_REACH)
			_hover_reach_cells.append(rc)
			if reached_weapon_cells.has(rc):
				if reached_weapon_cells[rc]:
					_add_star_at_cell(rc, DesignTokens.BRASS_BRIGHT)
				else:
					_add_star_at_cell(rc, DesignTokens.TEXT_DIM)
			else:
				_add_star_at_cell(rc, Color(DesignTokens.TEXT_DIM, 0.4))


func clear_hover_feedback() -> void:
	# Restore item visuals
	for placed_key in _item_visuals:
		var visual: Control = _item_visuals[placed_key]
		visual.modulate = _resting_tint(placed_key)
		if visual.z_index != 0:
			visual.set_hot(false)
	# Clear glow and reach cells
	for pos in _hover_reach_cells:
		if _cells.has(pos):
			_restore_cell_state(pos)
	_hover_reach_cells.clear()
	_clear_glow_overlays()
	_clear_star_overlays()
	# Clear purchasable cell highlight
	if _cells.has(_last_purchasable_cell):
		var prev: Control = _cells[_last_purchasable_cell]
		if prev.cell_state == prev.CellState.PURCHASABLE:
			prev.set_state(prev.CellState.INACTIVE)
	_last_purchasable_cell = Vector2i(-1, -1)


## Legacy methods — delegate to new system for backward compatibility
func highlight_modifier_connections(placed: GridInventory.PlacedItem) -> void:
	show_hover_feedback(placed)

func clear_highlights() -> void:
	clear_hover_feedback()

func clear_item_highlights() -> void:
	clear_hover_feedback()


# ---------------------------------------------------------------------------
# Upgrade & Ingredient Highlights
# ---------------------------------------------------------------------------

func highlight_upgradeable_items(dragged_item: ItemData) -> void:
	if not _grid_inventory or not dragged_item:
		return
	for placed in _grid_inventory.get_all_placed_items():
		if ItemUpgradeSystem.can_upgrade(dragged_item, placed.item_data):
			for cell in placed.get_occupied_cells():
				if _cells.has(cell):
					_cells[cell].set_state(_cells[cell].CellState.UPGRADEABLE)


func clear_upgradeable_highlights() -> void:
	if not _grid_inventory:
		return
	for placed in _grid_inventory.get_all_placed_items():
		for cell in placed.get_occupied_cells():
			if _cells.has(cell) and _cells[cell].cell_state == _cells[cell].CellState.UPGRADEABLE:
				_cells[cell].set_state(_cells[cell].CellState.OCCUPIED)


func highlight_matching_ingredient(ingredient: CraftingIngredient) -> void:
	if not _grid_inventory or not ingredient:
		return
	for placed in _grid_inventory.get_all_placed_items():
		if CraftingSystem.item_matches(placed.item_data, ingredient):
			for cell in placed.get_occupied_cells():
				if _cells.has(cell):
					_cells[cell].set_state(_cells[cell].CellState.INGREDIENT_MATCH)


func clear_ingredient_highlights() -> void:
	if not _grid_inventory:
		return
	for placed in _grid_inventory.get_all_placed_items():
		for cell in placed.get_occupied_cells():
			if _cells.has(cell) and _cells[cell].cell_state == _cells[cell].CellState.INGREDIENT_MATCH:
				_cells[cell].set_state(_cells[cell].CellState.OCCUPIED)


func set_cell_purchasable(cell: Vector2i) -> void:
	if _cells.has(_last_purchasable_cell):
		var prev: Control = _cells[_last_purchasable_cell]
		if prev.cell_state == prev.CellState.PURCHASABLE:
			prev.set_state(prev.CellState.INACTIVE)
	_last_purchasable_cell = Vector2i(-1, -1)
	if _cells.has(cell):
		var cell_node: Control = _cells[cell]
		if cell_node.cell_state == cell_node.CellState.INACTIVE:
			cell_node.set_state(cell_node.CellState.PURCHASABLE)
			_last_purchasable_cell = cell


# ---------------------------------------------------------------------------
# Coordinate Conversion
# ---------------------------------------------------------------------------

func world_to_grid(screen_pos: Vector2) -> Vector2i:
	var local_pos: Vector2 = screen_pos - _cells_layer.global_position
	var gx: int = floori(local_pos.x / cell_size) + _grid_origin.x
	var gy: int = floori(local_pos.y / cell_size) + _grid_origin.y
	return Vector2i(gx, gy)


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var grid_pos: Vector2i = world_to_grid(event.global_position)
		if _cells.has(grid_pos):
			if grid_pos != _last_hovered_cell:
				_last_hovered_cell = grid_pos
				cell_hovered.emit(grid_pos)
		elif _last_hovered_cell != Vector2i(-1, -1):
			_last_hovered_cell = Vector2i(-1, -1)
			cell_exited.emit()

	if event is InputEventMouseButton:
		var grid_pos: Vector2i = world_to_grid(event.global_position)
		if _cells.has(grid_pos):
			if event.pressed and event.double_click and event.button_index == MOUSE_BUTTON_LEFT \
					and cell_double_clicked.has_connections():
				cell_double_clicked.emit(grid_pos)
			elif event.pressed:
				cell_pressed.emit(grid_pos, event.button_index)
				cell_clicked.emit(grid_pos, event.button_index)
			else:
				cell_released.emit(grid_pos, event.button_index)


func _on_mouse_exited() -> void:
	if _last_hovered_cell != Vector2i(-1, -1):
		_last_hovered_cell = Vector2i(-1, -1)
		cell_exited.emit()


# ---------------------------------------------------------------------------
# Internal — Cell Building
# ---------------------------------------------------------------------------

func _build_cells() -> void:
	for child in _cells_layer.get_children():
		child.queue_free()
	_cells.clear()
	if not _grid_inventory:
		return

	var template: GridTemplate = _grid_inventory.grid_template

	# Determine positions to render (layout cells or full bounding box)
	var positions: Array[Vector2i] = []
	if template.layout_cells.is_empty():
		for y in range(template.height):
			for x in range(template.width):
				positions.append(Vector2i(x, y))
	else:
		positions = template.layout_cells.duplicate()

	# Compute origin
	if not positions.is_empty():
		var min_x: int = positions[0].x
		var min_y: int = positions[0].y
		for pos in positions:
			min_x = mini(min_x, pos.x)
			min_y = mini(min_y, pos.y)
		_grid_origin = Vector2i(min_x, min_y)
	else:
		_grid_origin = Vector2i.ZERO

	# Compute extent
	var max_x: int = _grid_origin.x
	var max_y: int = _grid_origin.y
	for pos in positions:
		max_x = maxi(max_x, pos.x)
		max_y = maxi(max_y, pos.y)
	_grid_width_cells = max_x - _grid_origin.x + 1
	_grid_height_cells = max_y - _grid_origin.y + 1

	# Always start at max — layout hasn't settled yet when _build_cells runs.
	# _deferred_resize will shrink if the container is genuinely smaller.
	cell_size = max_cell_size

	# Create cell nodes
	for pos in positions:
		var cell_node: Control = GridCellScene.instantiate()
		cell_node.position = Vector2((pos.x - _grid_origin.x) * cell_size, (pos.y - _grid_origin.y) * cell_size)
		cell_node.setup(pos)
		if not template.is_cell_active(pos):
			cell_node.set_state(cell_node.CellState.INACTIVE)
		cell_node.material = _cells_material
		_cells_layer.add_child(cell_node)
		var sz := Vector2(cell_size, cell_size)
		cell_node.custom_minimum_size = sz
		cell_node.size = sz
		_cells[pos] = cell_node

	custom_minimum_size = Vector2(_grid_width_cells * cell_size, _grid_height_cells * cell_size)
	size = custom_minimum_size
	queue_redraw()
	call_deferred("_deferred_resize")


func _recompute_cell_size() -> void:
	if _grid_width_cells <= 0 or _grid_height_cells <= 0:
		cell_size = CELL_SIZE_MIN
		return
	var available: Vector2 = _get_available_space()
	@warning_ignore("integer_division")
	var fit_w: int = int(available.x) / _grid_width_cells
	@warning_ignore("integer_division")
	var fit_h: int = int(available.y) / _grid_height_cells
	cell_size = clampi(mini(fit_w, fit_h), CELL_SIZE_MIN, max_cell_size)


func _get_available_space() -> Vector2:
	if space_source and space_source.size.x > 0.0:
		return space_source.size
	var node: Control = get_parent() as Control
	while node:
		if node.size.x > 0.0 and node.size.y > 0.0:
			return node.size
		node = node.get_parent() as Control
	return get_viewport_rect().size * 0.7


func _deferred_resize() -> void:
	var old_size: int = cell_size
	_recompute_cell_size()
	if cell_size != old_size:
		for pos: Vector2i in _cells:
			var cell_node: Control = _cells[pos]
			cell_node.position = Vector2((pos.x - _grid_origin.x) * cell_size, (pos.y - _grid_origin.y) * cell_size)
			var sz := Vector2(cell_size, cell_size)
			cell_node.custom_minimum_size = sz
			cell_node.size = sz
		custom_minimum_size = Vector2(_grid_width_cells * cell_size, _grid_height_cells * cell_size)
		size = custom_minimum_size
		queue_redraw()
	_update_item_visuals()


# ---------------------------------------------------------------------------
# Internal — Item Visuals
# ---------------------------------------------------------------------------

func _update_item_visuals() -> void:
	for child in _items_layer.get_children():
		child.queue_free()
	_item_visuals.clear()
	if not _grid_inventory:
		return
	for i in range(_grid_inventory.get_all_placed_items().size()):
		var placed: GridInventory.PlacedItem = _grid_inventory.get_all_placed_items()[i]
		_create_item_visual(placed)


func _create_item_visual(placed: GridInventory.PlacedItem) -> void:
	var cells: Array[Vector2i] = placed.get_occupied_cells()
	if cells.is_empty():
		return

	var top_left: Vector2i = cells[0]
	for cell in cells:
		top_left = top_left.min(cell)
	var relative: Array[Vector2i] = []
	for cell in cells:
		relative.append(cell - top_left)
	var visual: Control = _GridItem.new()
	visual.position = _cell_position(top_left)
	_items_layer.add_child(visual)
	visual.setup(placed, relative, cell_size)
	visual.modulate = _resting_tint(placed)
	_item_visuals[placed] = visual


## Items the current filter hides are dimmed, not removed: they keep their cells.
func _resting_tint(placed: GridInventory.PlacedItem) -> Color:
	if _filter.is_valid() and not _filter.call(placed.item_data):
		return _DIMMED
	return Color.WHITE


func _cell_position(cell: Vector2i) -> Vector2:
	return Vector2(cell - _grid_origin) * cell_size


# ---------------------------------------------------------------------------
# Internal — Stars & Reach
# ---------------------------------------------------------------------------

func _add_glow_for_item(item_cells: Array[Vector2i]) -> void:
	## Creates an animated glow border following the exact shape of an item on the overlay layer.
	## Draws border segments only on outer edges (where no neighbor cell exists).
	if item_cells.is_empty():
		return

	var cell_set: Dictionary = {}
	for c in item_cells:
		cell_set[c] = true

	var cs: int = cell_size
	var bw: float = 3.0
	var container := Control.new()
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_layer.add_child(container)
	_glow_overlays.append(container)

	# Shared animated color — all segments reference the same ColorRect array
	var segments: Array[ColorRect] = []
	var color_a := DesignTokens.FLAME_PALE

	for pos in item_cells:
		var px: float = float((pos.x - _grid_origin.x) * cs)
		var py: float = float((pos.y - _grid_origin.y) * cs)

		# Top edge
		if not cell_set.has(Vector2i(pos.x, pos.y - 1)):
			var seg := ColorRect.new()
			seg.position = Vector2(px, py - bw)
			seg.size = Vector2(cs, bw)
			seg.color = color_a
			seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			container.add_child(seg)
			segments.append(seg)
		# Bottom edge
		if not cell_set.has(Vector2i(pos.x, pos.y + 1)):
			var seg := ColorRect.new()
			seg.position = Vector2(px, py + cs)
			seg.size = Vector2(cs, bw)
			seg.color = color_a
			seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			container.add_child(seg)
			segments.append(seg)
		# Left edge
		if not cell_set.has(Vector2i(pos.x - 1, pos.y)):
			var seg := ColorRect.new()
			seg.position = Vector2(px - bw, py)
			seg.size = Vector2(bw, cs)
			seg.color = color_a
			seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			container.add_child(seg)
			segments.append(seg)
		# Right edge
		if not cell_set.has(Vector2i(pos.x + 1, pos.y)):
			var seg := ColorRect.new()
			seg.position = Vector2(px + cs, py)
			seg.size = Vector2(bw, cs)
			seg.color = color_a
			seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			container.add_child(seg)
			segments.append(seg)

	# Animate all segments together
	if not segments.is_empty():
		var tween := container.create_tween().set_loops()
		tween.tween_callback(func() -> void:
			for seg in segments:
				seg.color = DesignTokens.FLAME_PALE
		)
		tween.tween_interval(0.5)
		tween.tween_callback(func() -> void:
			for seg in segments:
				seg.color = DesignTokens.FLAME
		)
		tween.tween_interval(0.5)


func _clear_glow_overlays() -> void:
	for glow in _glow_overlays:
		if is_instance_valid(glow):
			glow.queue_free()
	_glow_overlays.clear()


## A line that shoots from the item under the cursor to a linked one.
func _add_link(from: GridInventory.PlacedItem, to: GridInventory.PlacedItem) -> void:
	if not _item_visuals.has(from) or not _item_visuals.has(to):
		return
	var start: Vector2 = _item_visuals[from].position + _item_visuals[from].size / 2.0
	var end: Vector2 = _item_visuals[to].position + _item_visuals[to].size / 2.0
	for stroke in [[7.0, DesignTokens.FLAME], [2.5, DesignTokens.FLAME_PALE]]:
		var line := Line2D.new()
		line.width = stroke[0]
		line.default_color = stroke[1]
		line.points = PackedVector2Array([start, start])
		_overlay_layer.add_child(line)
		_glow_overlays.append(line)
		line.create_tween().tween_method(
			func(reached: Vector2) -> void: line.set_point_position(1, reached), start, end, 0.18)


func _add_star_at_cell(cell_pos: Vector2i, color: Color) -> void:
	if not _cells.has(cell_pos):
		return
	var label := Label.new()
	label.text = "\u2605"
	@warning_ignore("integer_division")
	label.add_theme_font_size_override("font_size", maxi(cell_size / 2, 10))
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 2)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = Vector2((cell_pos.x - _grid_origin.x) * cell_size, (cell_pos.y - _grid_origin.y) * cell_size)
	label.size = Vector2(cell_size, cell_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_layer.add_child(label)
	_star_overlays.append(label)


func _clear_star_overlays() -> void:
	for star in _star_overlays:
		if is_instance_valid(star):
			star.queue_free()
	_star_overlays.clear()


func _clear_hover_reach_cells() -> void:
	for cell_pos in _hover_reach_cells:
		if _cells.has(cell_pos):
			_restore_cell_state(cell_pos)
	_hover_reach_cells.clear()


func _show_modifier_reach_preview(shape_cells: Array[Vector2i], grid_pos: Vector2i, item_data: ItemData, rotation: int = 0) -> void:
	var reach_pattern: Array[Vector2i] = item_data.get_reach_cells(rotation)
	var affected_cells: Array[Vector2i] = []
	for cell_offset in shape_cells:
		var modifier_cell: Vector2i = grid_pos + cell_offset
		for offset in reach_pattern:
			var target_cell: Vector2i = modifier_cell + offset
			if not affected_cells.has(target_cell):
				affected_cells.append(target_cell)
	for cell in affected_cells:
		if _cells.has(cell):
			var is_part_of_shape: bool = false
			for so in shape_cells:
				if grid_pos + so == cell:
					is_part_of_shape = true
					break
			if not is_part_of_shape:
				_cells[cell].set_state(_cells[cell].CellState.MODIFIER_REACH)
				_preview_modified_cells.append(cell)


func _pick_best_reaching_cell(modifier: GridInventory.PlacedItem, target_cells: Array[Vector2i]) -> Vector2i:
	## Returns the modifier's occupied cell closest to the target cells.
	var mod_cells: Array[Vector2i] = modifier.get_occupied_cells()
	var reach: int = modifier.item_data.modifier_reach
	var reach_pattern: Array[Vector2i] = modifier.item_data.get_reach_cells(modifier.rotation)
	var best: Vector2i = Vector2i(-999, -999)
	var best_dist: float = INF
	for mc in mod_cells:
		for offset in reach_pattern:
			var reached: Vector2i = mc + offset
			if target_cells.has(reached):
				var dist: float = float(mc.x * mc.x + mc.y * mc.y)
				if dist < best_dist:
					best_dist = dist
					best = mc
	return best


func _restore_cell_state(pos: Vector2i) -> void:
	## Restores a cell to its correct state based on the data model.
	if not _cells.has(pos) or not _grid_inventory:
		return
	var cell_node: Control = _cells[pos]
	if not _grid_inventory.grid_template.is_cell_active(pos):
		cell_node.set_state(cell_node.CellState.INACTIVE)
		return
	var placed: GridInventory.PlacedItem = _grid_inventory.get_item_at(pos)
	if placed:
		cell_node.set_state(cell_node.CellState.OCCUPIED)
	else:
		cell_node.set_state(cell_node.CellState.EMPTY)
