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
const COLOR_FILL    := Color(0.22, 0.18, 0.27)  # fallback / junction rooms
const COLOR_BORDER  := Color(0.70, 0.70, 0.70, 1.0)
const COLOR_CURRENT := Color(0.35, 0.65, 1.00, 1.0)

## Per-RoomType fill colours — index matches Enums.RoomType order.
const ROOM_COLORS := [
	Color(0.22, 0.48, 0.24), # 0  ENTRANCE  — green
	Color(0.58, 0.36, 0.10), # 1  EXIT      — amber
	Color(0.52, 0.16, 0.14), # 2  COMBAT    — red
	Color(0.38, 0.06, 0.06), # 3  BOSS      — deep red
	Color(0.16, 0.26, 0.52), # 4  EVENT     — blue
	Color(0.22, 0.18, 0.27), # 5  JUNCTION  — default grey
	Color(0.38, 0.22, 0.52), # 6  SHOP      — purple
	Color(0.16, 0.30, 0.52), # 7  REST      — slate blue
	Color(0.14, 0.42, 0.38), # 8  CURE      — teal
	Color(0.52, 0.44, 0.08), # 9  SHRINE    — gold
	Color(0.60, 0.52, 0.06), # 10 VAULT     — bright gold
	Color(0.38, 0.12, 0.46), # 11 ITEM_DEAL — violet
	Color(0.58, 0.28, 0.06), # 12 CHALLENGE — orange
	Color(0.44, 0.32, 0.10), # 13 CACHE     — bronze
	Color(0.16, 0.38, 0.68), # 14 PASSAGE   — sky blue
	Color(0.54, 0.22, 0.30), # 15 NPC       — rose
	]


## Icon colours (drawn over the room fill).
const COLOR_ICON       := Color(0.95, 0.93, 0.88, 0.95)
const COLOR_ICON_USED  := Color(0.48, 0.48, 0.48, 0.85)
## Used rooms: fill is lerped toward this grey.
const COLOR_USED_FILL  := Color(0.22, 0.22, 0.24)
const USED_FILL_WEIGHT := 0.75

var _dungeon_data: DungeonData = null
var _revealed: Dictionary      = {}   # room_id (String) → true
var _used: Dictionary          = {}   # room_id (String) → true (content spent — greyed out)
var _current_room_id: String   = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(dungeon_data: DungeonData) -> void:
	_dungeon_data = dungeon_data
	_revealed.clear()
	_used.clear()
	_current_room_id = ""
	_resize()
	queue_redraw()


func reveal_room(room_id: String) -> void:
	_revealed[room_id] = true
	queue_redraw()


## Mark a room's content as spent (fight won, one-time room used, chest emptied).
## The room square and its icon render greyed out.
func set_room_used(room_id: String) -> void:
	_used[room_id] = true
	queue_redraw()


func is_room_used(room_id: String) -> bool:
	return _used.has(room_id)


## Room ids revealed so far (dungeon run save).
func get_revealed_ids() -> Array:
	return _revealed.keys()


## Room ids whose content is spent (dungeon run save).
func get_used_ids() -> Array:
	return _used.keys()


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


## Draw one room: filled square + type icon + 4 walls (solid or with door gap).
func _draw_room(rd: RoomData, cx: float, cy: float) -> void:
	var idx: int = rd.room_type
	var used: bool = _used.has(rd.id)
	var fp: Vector2i = Vector2i(maxi(1, rd.footprint.x), maxi(1, rd.footprint.y))
	var w: float = CELL_SIZE + (fp.x - 1) * CELL_STEP
	var h: float = CELL_SIZE + (fp.y - 1) * CELL_STEP
	var fill: Color = ROOM_COLORS[idx] if idx >= 0 and idx < ROOM_COLORS.size() else COLOR_FILL
	if used:
		fill = fill.lerp(COLOR_USED_FILL, USED_FILL_WEIGHT)
	draw_rect(Rect2(cx, cy, w, h), fill)
	_draw_icon(idx, Vector2(cx + w * 0.5, cy + h * 0.5), fill, used)
	var col: Color = COLOR_CURRENT if rd.id == _current_room_id else COLOR_BORDER
	_wall_h(cx, cy,     w, col, rd.connections.has("N"))  # top
	_wall_h(cx, cy + h, w, col, rd.connections.has("S"))  # bottom
	_wall_v(cx,     cy, h, col, rd.connections.has("W"))  # left
	_wall_v(cx + w, cy, h, col, rd.connections.has("E"))  # right


## Small procedural icon per room type, centred at c. `fill` is the room's
## square colour (needed for cut-out shapes like the crescent moon).
func _draw_icon(room_type: int, c: Vector2, fill: Color, used: bool) -> void:
	var i: Color = COLOR_ICON_USED if used else COLOR_ICON
	var s: float = 7.0  # icon half-extent in px
	match room_type:
		Enums.RoomType.ENTRANCE:
			# Downward triangle — "you came in here".
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-s, -s * 0.7), c + Vector2(s, -s * 0.7), c + Vector2(0, s * 0.8)]), i)
		Enums.RoomType.EXIT:
			# Upward arrow — "the way out".
			draw_line(c + Vector2(0, s), c + Vector2(0, -s), i, 2.0)
			draw_line(c + Vector2(0, -s), c + Vector2(-s * 0.7, -s * 0.15), i, 2.0)
			draw_line(c + Vector2(0, -s), c + Vector2(s * 0.7, -s * 0.15), i, 2.0)
		Enums.RoomType.COMBAT:
			# Crossed swords.
			draw_line(c + Vector2(-s, -s), c + Vector2(s, s), i, 2.4)
			draw_line(c + Vector2(-s, s), c + Vector2(s, -s), i, 2.4)
		Enums.RoomType.BOSS:
			# Skull: dome + eye cut-outs + jaw.
			draw_circle(c + Vector2(0, -s * 0.15), s * 0.85, i)
			draw_circle(c + Vector2(-s * 0.35, -s * 0.3), s * 0.22, fill)
			draw_circle(c + Vector2(s * 0.35, -s * 0.3), s * 0.22, fill)
			draw_rect(Rect2(c + Vector2(-s * 0.4, s * 0.5), Vector2(s * 0.8, s * 0.4)), i)
		Enums.RoomType.EVENT:
			# Question mark: open arc + dot.
			draw_arc(c + Vector2(0, -s * 0.25), s * 0.55, PI, TAU + PI * 0.5, 12, i, 2.2)
			draw_circle(c + Vector2(0, s * 0.85), 1.7, i)
		Enums.RoomType.SHOP:
			# Coin: ring + slot.
			draw_arc(c, s * 0.8, 0.0, TAU, 20, i, 2.2)
			draw_line(c + Vector2(-s * 0.4, 0), c + Vector2(s * 0.4, 0), i, 2.0)
		Enums.RoomType.REST:
			# Crescent moon: circle with an offset cut-out in the fill colour.
			draw_circle(c, s * 0.8, i)
			draw_circle(c + Vector2(s * 0.45, -s * 0.25), s * 0.7, fill)
		Enums.RoomType.CURE:
			# Plus cross.
			draw_rect(Rect2(c + Vector2(-s * 0.25, -s * 0.8), Vector2(s * 0.5, s * 1.6)), i)
			draw_rect(Rect2(c + Vector2(-s * 0.8, -s * 0.25), Vector2(s * 1.6, s * 0.5)), i)
		Enums.RoomType.SHRINE:
			# Monolith: tall upward triangle.
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-s * 0.8, s * 0.8), c + Vector2(s * 0.8, s * 0.8), c + Vector2(0, -s * 0.9)]), i)
		Enums.RoomType.VAULT:
			# Keyhole: circle + downward taper.
			draw_circle(c + Vector2(0, -s * 0.3), s * 0.5, i)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-s * 0.35, s * 0.9), c + Vector2(s * 0.35, s * 0.9), c + Vector2(0, -s * 0.3)]), i)
		Enums.RoomType.ITEM_DEAL:
			# Gem: diamond.
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, -s), c + Vector2(s * 0.75, 0), c + Vector2(0, s), c + Vector2(-s * 0.75, 0)]), i)
		Enums.RoomType.CHALLENGE:
			# Exclamation mark.
			draw_rect(Rect2(c + Vector2(-s * 0.18, -s * 0.95), Vector2(s * 0.36, s * 1.1)), i)
			draw_circle(c + Vector2(0, s * 0.75), s * 0.22, i)
		Enums.RoomType.CACHE:
			# Chest: box outline + lid line.
			draw_rect(Rect2(c + Vector2(-s * 0.9, -s * 0.6), Vector2(s * 1.8, s * 1.2)), i, false, 2.0)
			draw_line(c + Vector2(-s * 0.9, -s * 0.1), c + Vector2(s * 0.9, -s * 0.1), i, 2.0)
		Enums.RoomType.PASSAGE:
			# Double chevron — "leads elsewhere".
			draw_line(c + Vector2(-s * 0.7, -s * 0.6), c + Vector2(0, 0), i, 2.2)
			draw_line(c + Vector2(0, 0), c + Vector2(-s * 0.7, s * 0.6), i, 2.2)
			draw_line(c + Vector2(s * 0.1, -s * 0.6), c + Vector2(s * 0.8, 0), i, 2.2)
			draw_line(c + Vector2(s * 0.8, 0), c + Vector2(s * 0.1, s * 0.6), i, 2.2)
		Enums.RoomType.NPC:
			# Person: head + shoulders.
			draw_circle(c + Vector2(0, -s * 0.45), s * 0.35, i)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-s * 0.7, s * 0.9), c + Vector2(s * 0.7, s * 0.9), c + Vector2(0, -s * 0.1)]), i)
		_:
			pass  # JUNCTION — no icon


## Horizontal wall at (x, y) spanning CELL_SIZE. If has_door, a centred gap is cut in.
func _wall_h(x: float, y: float, length: float, col: Color, has_door: bool) -> void:
	if has_door:
		var half: float = length * 0.5
		var dh: float   = DOOR_GAP * 0.5
		draw_line(Vector2(x,            y), Vector2(x + half - dh, y), col, LINE_W)
		draw_line(Vector2(x + half + dh, y), Vector2(x + length, y), col, LINE_W)
	else:
		draw_line(Vector2(x, y), Vector2(x + length, y), col, LINE_W)


## Vertical wall at (x, y) spanning CELL_SIZE. If has_door, a centred gap is cut in.
func _wall_v(x: float, y: float, length: float, col: Color, has_door: bool) -> void:
	if has_door:
		var half: float = length * 0.5
		var dh: float   = DOOR_GAP * 0.5
		draw_line(Vector2(x, y),            Vector2(x, y + half - dh), col, LINE_W)
		draw_line(Vector2(x, y + half + dh), Vector2(x, y + length), col, LINE_W)
	else:
		draw_line(Vector2(x, y), Vector2(x, y + length), col, LINE_W)


# --- layout ---

func _resize() -> void:
	if not _dungeon_data:
		return
	var max_gx: int = 0
	var max_gy: int = 0
	for i in range(_dungeon_data.rooms.size()):
		var rd: RoomData = _dungeon_data.rooms[i]
		max_gx = maxi(max_gx, rd.grid_position.x + maxi(1, rd.footprint.x) - 1)
		max_gy = maxi(max_gy, rd.grid_position.y + maxi(1, rd.footprint.y) - 1)

	var w: float = (max_gx + 1) * CELL_STEP + PADDING * 2
	var h: float = (max_gy + 1) * CELL_STEP + PADDING * 2
	size = Vector2(w, h)

	var vp: Vector2 = get_viewport().get_visible_rect().size
	position = Vector2(vp.x - w - MARGIN, MARGIN)
