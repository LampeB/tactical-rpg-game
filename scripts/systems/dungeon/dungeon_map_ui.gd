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
const HALF_CELL := CELL_SIZE / 2.0

## Colours per RoomType (index matches Enums.RoomType order).
const ROOM_COLORS := [
	Color(0.2,  0.7,  0.3 ), # 0  ENTRANCE  — green
	Color(0.8,  0.5,  0.1 ), # 1  EXIT      — orange
	Color(0.7,  0.2,  0.2 ), # 2  COMBAT    — red
	Color(0.4,  0.0,  0.0 ), # 3  BOSS      — dark red
	Color(0.2,  0.4,  0.8 ), # 4  EVENT     — blue
	Color(0.35, 0.35, 0.35), # 5  JUNCTION  — grey
	Color(0.6,  0.3,  0.75), # 6  SHOP      — purple
	Color(0.2,  0.5,  0.75), # 7  REST      — steel blue
	Color(0.2,  0.72, 0.65), # 8  CURE      — teal
	Color(0.75, 0.62, 0.1 ), # 9  SHRINE    — gold
	Color(0.82, 0.72, 0.0 ), # 10 VAULT     — bright gold
	Color(0.52, 0.1,  0.55), # 11 ITEM_DEAL — dark violet
	Color(0.82, 0.42, 0.0 ), # 12 CHALLENGE — burnt orange
	Color(0.62, 0.52, 0.2 ), # 13 CACHE     — bronze
	Color(0.3,  0.62, 0.92), # 14 PASSAGE   — sky blue
	Color(0.82, 0.42, 0.52), # 15 NPC       — rose
	]

const ROOM_LABELS := [
	"EN", "EX", "CM", "BS", "EV", "--",  # 0–5
	"SH", "RS", "CU", "SR", "VT", "DL",  # 6–11
	"CH", "CA", "PS", "NP",              # 12–15
	]

var _dungeon_id: String = ""
var _dungeon_data: _DungeonData = null
## room_id -> Button
var _cells: Dictionary = {}
## Pre-built list of line segments for _draw(): {from, to, color}
var _connections: Array = []
var _party_marker: Label = null
var _input_locked: bool = false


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
	var cell_ids: Array = _cells.keys()
	for i in range(cell_ids.size()):
		var rid: String = str(cell_ids[i])
		var btn: Button = _cells[rid]
		var explored: bool = rid in state.explored_room_ids
		var visible: bool = rid in visible_rooms
		var is_current: bool = rid == current_id
		if not visible:
			btn.visible = false
			continue
		btn.visible = true
		btn.disabled = _input_locked
		var room: _RoomData = DungeonManager._find_room(_dungeon_data, rid)
		if explored:
			var color: Color = _room_color(room)
			if is_current:
				color = color.lightened(0.35)
			_style_cell(btn, color, is_current)
			btn.text = ROOM_LABELS[room.room_type] if room else "?"
		else:
			_style_cell(btn, Color(0.15, 0.15, 0.15), false)
			btn.text = "?"
	_update_marker_position(current_id)
	_rebuild_connections(visible_rooms, state)
	queue_redraw()


func set_input_locked(locked: bool) -> void:
	_input_locked = locked
	var cell_ids: Array = _cells.keys()
	for i in range(cell_ids.size()):
		var btn: Button = _cells[str(cell_ids[i])]
		if btn.visible:
			btn.disabled = locked


## Tweens the party marker to the centre of room_id's cell. Returns the Tween so
## the caller can await its .finished signal.
func move_marker_to(room_id: String, duration: float) -> Tween:
	var tween: Tween = create_tween()
	var btn: Button = _cells.get(room_id)
	if not btn:
		tween.tween_interval(0.0)
		return tween
	var target: Vector2 = btn.position
	tween.tween_property(_party_marker, "position", target, duration).set_ease(Tween.EASE_IN_OUT)
	return tween


func _draw() -> void:
	for i in range(_connections.size()):
		var seg: Dictionary = _connections[i]
		draw_line(seg.from, seg.to, seg.color, 2.0)


# === Private ===

func _update_marker_position(current_id: String) -> void:
	if not _party_marker or current_id.is_empty():
		return
	var btn: Button = _cells.get(current_id)
	if btn:
		_party_marker.position = btn.position
		_party_marker.visible = true


func _rebuild_connections(visible_rooms: Array[String], state: DungeonManager.DungeonState) -> void:
	_connections.clear()
	if not _dungeon_data:
		return
	var drawn: Dictionary = {}
	for i in range(_dungeon_data.rooms.size()):
		var room: _RoomData = _dungeon_data.rooms[i] as _RoomData
		if not room or not room.id in visible_rooms:
			continue
		var btn_a: Button = _cells.get(room.id)
		if not btn_a:
			continue
		var center_a: Vector2 = btn_a.position + Vector2(HALF_CELL, HALF_CELL)
		var dirs: Array = room.connections.keys()
		for j in range(dirs.size()):
			var neighbor_id: String = str(room.connections[str(dirs[j])])
			if not neighbor_id in visible_rooms:
				continue
			var pair_key: String = (room.id + "|" + neighbor_id) if room.id < neighbor_id \
				else (neighbor_id + "|" + room.id)
			if drawn.has(pair_key):
				continue
			drawn[pair_key] = true
			var btn_b: Button = _cells.get(neighbor_id)
			if not btn_b:
				continue
			var center_b: Vector2 = btn_b.position + Vector2(HALF_CELL, HALF_CELL)
			var both_explored: bool = room.id in state.explored_room_ids \
				and neighbor_id in state.explored_room_ids
			var color: Color = Color(0.55, 0.55, 0.55) if both_explored else Color(0.25, 0.25, 0.25)
			_connections.append({"from": center_a, "to": center_b, "color": color})


func _build_grid() -> void:
	for child in get_children():
		child.queue_free()
	_cells.clear()
	_party_marker = null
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
	_create_party_marker()


func _create_party_marker() -> void:
	_party_marker = Label.new()
	_party_marker.text = "★"
	_party_marker.add_theme_color_override("font_color", Color.YELLOW)
	_party_marker.add_theme_font_size_override("font_size", 24)
	_party_marker.custom_minimum_size = Vector2(CELL_SIZE, CELL_SIZE)
	_party_marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_party_marker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_party_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_party_marker.visible = false
	add_child(_party_marker)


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
