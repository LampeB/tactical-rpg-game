extends Control
## Minimap CanvasLayer overlay for the dungeon world.
## Each revealed room is drawn as a square. Walls without doors are solid lines.
## Walls with a door show two short segments with a gap in the centre (a doorway).
## Connected revealed rooms are joined by a filled corridor strip in the inter-room gap.

const CELL_SIZE := 32.0   # px — room square size
const CELL_STEP := 44.0   # px — distance between room origins (gap = 12 px)
const PADDING   := 14.0   # px — inner padding
const MARGIN    := 12.0   # px — distance from screen edge
const LINE_W    := 2.0    # wall line width
const DOOR_GAP  := 10.0   # px — opening width cut into the wall line

const COLOR_BG      := Color(0.08, 0.07, 0.12, 0.85)
const COLOR_FILL    := Color(0.22, 0.18, 0.27)
const COLOR_BORDER  := Color(0.70, 0.70, 0.70, 1.0)
const COLOR_CURRENT := Color(0.35, 0.65, 1.00, 1.0)


var _dungeon_data: DungeonData = null
var _revealed: Dictionary      = {}   # room_id (String) → true
var _current_room_id: String   = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(dungeon_data: DungeonData) -> void:
	_dungeon_data = dungeon_data
	_revealed.clear()
	_current_room_id = ""
	_resize()
	queue_redraw()


func reveal_room(room_id: String) -> void:
	_revealed[room_id] = true
	queue_redraw()


func set_current_room(room_id: String) -> void:
	_current_room_id = room_id
	queue_redraw()


# --- drawing ---

func _draw() -> void:
	if not _dungeon_data:
		return

	draw_rect(Rect2(Vector2.ZERO, size), COLOR_BG)

	# First pass: corridors between connected revealed rooms (drawn under rooms).
	for i in range(_dungeon_data.rooms.size()):
		var rd: RoomData = _dungeon_data.rooms[i]
		if not _revealed.has(rd.id):
			continue
		var cx: float = PADDING + rd.grid_position.x * CELL_STEP
		var cy: float = PADDING + rd.grid_position.y * CELL_STEP
		_draw_corridors(rd, cx, cy)

	# Second pass: room squares on top of corridors.
	for i in range(_dungeon_data.rooms.size()):
		var rd: RoomData = _dungeon_data.rooms[i]
		if not _revealed.has(rd.id):
			continue
		var cx: float = PADDING + rd.grid_position.x * CELL_STEP
		var cy: float = PADDING + rd.grid_position.y * CELL_STEP
		_draw_room(rd, cx, cy)


## Draw filled corridor strips for "S" and "E" connections only (avoids drawing each twice).
## Both neighbour rooms must be revealed for the corridor to appear.
func _draw_corridors(rd: RoomData, cx: float, cy: float) -> void:
	var half: float = CELL_SIZE * 0.5
	var dh: float   = DOOR_GAP  * 0.5
	var gap: float  = CELL_STEP - CELL_SIZE  # 12 px — space between adjacent rooms

	if rd.connections.has("S"):
		var nbr_id: String = str(rd.connections["S"])
		if _revealed.has(nbr_id):
			var rx: float = cx + half - dh
			var ry: float = cy + CELL_SIZE
			var col: Color = COLOR_CURRENT if (rd.id == _current_room_id or nbr_id == _current_room_id) else COLOR_BORDER
			draw_rect(Rect2(rx, ry, DOOR_GAP, gap), COLOR_FILL)
			draw_line(Vector2(rx,            ry), Vector2(rx,            ry + gap), col, LINE_W)
			draw_line(Vector2(rx + DOOR_GAP, ry), Vector2(rx + DOOR_GAP, ry + gap), col, LINE_W)

	if rd.connections.has("E"):
		var nbr_id: String = str(rd.connections["E"])
		if _revealed.has(nbr_id):
			var rx: float = cx + CELL_SIZE
			var ry: float = cy + half - dh
			var col: Color = COLOR_CURRENT if (rd.id == _current_room_id or nbr_id == _current_room_id) else COLOR_BORDER
			draw_rect(Rect2(rx, ry, gap, DOOR_GAP), COLOR_FILL)
			draw_line(Vector2(rx,       ry           ), Vector2(rx + gap, ry           ), col, LINE_W)
			draw_line(Vector2(rx,       ry + DOOR_GAP), Vector2(rx + gap, ry + DOOR_GAP), col, LINE_W)


## Draw one room: filled square + 4 walls (solid or with door gap).
func _draw_room(rd: RoomData, cx: float, cy: float) -> void:
	draw_rect(Rect2(cx, cy, CELL_SIZE, CELL_SIZE), COLOR_FILL)
	var col: Color = COLOR_CURRENT if rd.id == _current_room_id else COLOR_BORDER
	_wall_h(cx, cy,             col, rd.connections.has("N"))  # top
	_wall_h(cx, cy + CELL_SIZE, col, rd.connections.has("S"))  # bottom
	_wall_v(cx,             cy, col, rd.connections.has("W"))  # left
	_wall_v(cx + CELL_SIZE, cy, col, rd.connections.has("E"))  # right


## Horizontal wall at (x, y) spanning CELL_SIZE. If has_door, a centred gap is cut in.
func _wall_h(x: float, y: float, col: Color, has_door: bool) -> void:
	if has_door:
		var half: float = CELL_SIZE * 0.5
		var dh: float   = DOOR_GAP  * 0.5
		draw_line(Vector2(x,            y), Vector2(x + half - dh, y), col, LINE_W)
		draw_line(Vector2(x + half + dh, y), Vector2(x + CELL_SIZE, y), col, LINE_W)
	else:
		draw_line(Vector2(x, y), Vector2(x + CELL_SIZE, y), col, LINE_W)


## Vertical wall at (x, y) spanning CELL_SIZE. If has_door, a centred gap is cut in.
func _wall_v(x: float, y: float, col: Color, has_door: bool) -> void:
	if has_door:
		var half: float = CELL_SIZE * 0.5
		var dh: float   = DOOR_GAP  * 0.5
		draw_line(Vector2(x, y),            Vector2(x, y + half - dh), col, LINE_W)
		draw_line(Vector2(x, y + half + dh), Vector2(x, y + CELL_SIZE), col, LINE_W)
	else:
		draw_line(Vector2(x, y), Vector2(x, y + CELL_SIZE), col, LINE_W)


# --- layout ---

func _resize() -> void:
	if not _dungeon_data:
		return
	var max_gx: int = 0
	var max_gy: int = 0
	for i in range(_dungeon_data.rooms.size()):
		var rd: RoomData = _dungeon_data.rooms[i]
		max_gx = maxi(max_gx, rd.grid_position.x)
		max_gy = maxi(max_gy, rd.grid_position.y)

	var w: float = (max_gx + 1) * CELL_STEP + PADDING * 2
	var h: float = (max_gy + 1) * CELL_STEP + PADDING * 2
	size = Vector2(w, h)

	var vp: Vector2 = get_viewport().get_visible_rect().size
	position = Vector2(vp.x - w - MARGIN, MARGIN)
