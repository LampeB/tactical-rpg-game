extends Control
## Draws the dungeon grid map with fog-of-war. Rooms are coloured by type.
## Explored rooms are fully visible; adjacent-but-unvisited rooms show as '?';
## unreachable/hidden rooms are invisible. Emits room_clicked when a cell is pressed.

signal room_clicked(room_id: String)

const _DungeonData := preload("res://scripts/resources/dungeon/dungeon_data.gd")
const _RoomData := preload("res://scripts/resources/dungeon/room_data.gd")

const CELL_SIZE := 64
const CELL_GAP := 8
const CELL_TOTAL := CELL_SIZE + CELL_GAP

## Colours per RoomType (index matches Enums.RoomType order).
const ROOM_COLORS := [
	Color(0.2, 0.7, 0.3),   # ENTRANCE  — green
	Color(0.8, 0.5, 0.1),   # EXIT      — orange
	Color(0.7, 0.2, 0.2),   # COMBAT    — red
	Color(0.4, 0.0, 0.0),   # BOSS      — dark red
	Color(0.2, 0.4, 0.8),   # EVENT     — blue
	Color(0.35, 0.35, 0.35),# EMPTY     — grey
]

const ROOM_LABELS := ["EN", "EX", "CM", "BS", "EV", "--"]

var _dungeon_id: String = ""
var _dungeon_data: _DungeonData = null
## room_id -> Button
var _cells: Dictionary = {}


func setup(dungeon_id: String, dungeon_data: _DungeonData) -> void:
	_dungeon_id = dungeon_id
	_dungeon_data = dungeon_data
	_build_grid()
	refresh()


func refresh() -> void:
	if not _dungeon_data:
		return
	var visible_rooms: Array[String] = DungeonManager.get_visible_rooms(_dungeon_id)
	var state: DungeonManager.DungeonState = DungeonManager.get_or_create_state(_dungeon_id)
	var current_id: String = state.current_room_id
	var neighbor_ids: Array = DungeonManager.get_neighbors(_dungeon_id, current_id).values()
	var cell_ids: Array = _cells.keys()
	for i in range(cell_ids.size()):
		var rid: String = str(cell_ids[i])
		var btn: Button = _cells[rid]
		var explored: bool = rid in state.explored_room_ids
		var visible: bool = rid in visible_rooms
		var is_current: bool = rid == current_id
		var is_neighbor: bool = rid in neighbor_ids
		if not visible:
			btn.visible = false
			continue
		btn.visible = true
		var room: _RoomData = DungeonManager._find_room(_dungeon_data, rid)
		if explored:
			var color: Color = _room_color(room)
			if is_current:
				color = color.lightened(0.35)
			_style_cell(btn, color, is_current)
			btn.text = ROOM_LABELS[room.room_type] if room else "?"
			btn.disabled = not is_neighbor and not explored
		else:
			_style_cell(btn, Color(0.15, 0.15, 0.15), false)
			btn.text = "?"
			btn.disabled = true


# === Private ===

func _build_grid() -> void:
	for child in get_children():
		child.queue_free()
	_cells.clear()
	if not _dungeon_data:
		return
	for i in range(_dungeon_data.rooms.size()):
		var room: _RoomData = _dungeon_data.rooms[i] as _RoomData
		if not room:
			continue
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(CELL_SIZE, CELL_SIZE)
		btn.position = Vector2(room.grid_position.x * CELL_TOTAL, room.grid_position.y * CELL_TOTAL)
		btn.text = ""
		btn.visible = false
		var rid: String = room.id
		btn.pressed.connect(_on_cell_pressed.bind(rid))
		add_child(btn)
		_cells[rid] = btn
	_center_grid()


func _center_grid() -> void:
	if _dungeon_data.rooms.is_empty():
		return
	var min_x: int = 9999
	var min_y: int = 9999
	for i in range(_dungeon_data.rooms.size()):
		var room: _RoomData = _dungeon_data.rooms[i] as _RoomData
		if not room:
			continue
		if room.grid_position.x < min_x:
			min_x = room.grid_position.x
		if room.grid_position.y < min_y:
			min_y = room.grid_position.y
	var offset: Vector2 = Vector2(-min_x * CELL_TOTAL, -min_y * CELL_TOTAL)
	var cell_ids: Array = _cells.keys()
	for i in range(cell_ids.size()):
		var btn: Button = _cells[str(cell_ids[i])]
		btn.position += offset


func _style_cell(btn: Button, color: Color, highlighted: bool) -> void:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.border_width_left = 2 if highlighted else 1
	style.border_width_right = 2 if highlighted else 1
	style.border_width_top = 2 if highlighted else 1
	style.border_width_bottom = 2 if highlighted else 1
	style.border_color = Color.WHITE if highlighted else Color(0.6, 0.6, 0.6)
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	btn.add_theme_stylebox_override("normal", style)
	btn.add_theme_stylebox_override("hover", style)
	btn.add_theme_stylebox_override("pressed", style)
	btn.add_theme_stylebox_override("disabled", style)


func _room_color(room: _RoomData) -> Color:
	if not room:
		return Color(0.35, 0.35, 0.35)
	var idx: int = room.room_type
	if idx >= 0 and idx < ROOM_COLORS.size():
		return ROOM_COLORS[idx]
	return Color(0.35, 0.35, 0.35)


func _on_cell_pressed(room_id: String) -> void:
	room_clicked.emit(room_id)
