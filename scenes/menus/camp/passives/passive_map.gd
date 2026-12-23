extends Control
## The whole tree of passives, fitted to its room: what the hero knows in their
## colour, what they can learn next outlined, and the way to the chosen one.

## The cursor is on a passive ("" when it leaves).
signal pointed(id: String)
signal picked(id: String)
signal double_picked(id: String)

const _Glyphs := preload("res://scenes/menus/camp/passives/passive_glyphs.gd")
const _MARGIN := 44.0
## Side of a tile by PassiveNodeData.Tier.
const _SIDES: Array[float] = [50.0, 58.0, 66.0]
const _REACH := 32.0  ## how far from its centre a passive takes the cursor
const _OUTLINE := 3.0
const _GLYPH_RATIO := 0.7
const _LINK_CUBE := 5.0
const _LINK_GAP := 12.0
const _KNOWN_LINK := 7.0
const _REVEAL_TIME := 0.45
const _BURST_TIME := 0.5
const _BURST_GROWTH := 0.55

var _tree: PassiveTreeData = null
var _known: Array = []
var _open: Array = []  ## can be learnt now
var _route: Array = []
var _selected: String = ""
var _pointed: String = ""
var _clicked: String = ""
var _bounds := Rect2()
var _accent: Color = DesignTokens.FLAME
var _fresh: Array = []  ## just learnt
var _distances: Dictionary = {}  ## id -> 0 (the hero's first passives) to 1, for the entrance
var _reveal: float = 1.0
var _burst: float = 1.0
var _reveal_tween: Tween = null
var _burst_tween: Tween = null


## `starts`: where the map appears from.
func setup(tree: PassiveTreeData, starts: Array, accent: Color) -> void:
	_tree = tree
	_accent = accent
	_fresh = []
	_pointed = ""
	_clicked = ""
	_bounds = _measure_bounds()
	_measure_distances(starts)
	_reveal = 0.0
	if _reveal_tween:
		_reveal_tween.kill()
	_reveal_tween = create_tween()
	_reveal_tween.tween_method(_set_reveal, 0.0, 1.0, _REVEAL_TIME)


func show_state(known: Array, open: Array) -> void:
	_known = known.duplicate()
	_open = open
	queue_redraw()


func show_route(selected: String, route: Array) -> void:
	_selected = selected
	_route = route
	queue_redraw()


## Makes the passives just learnt jump.
func celebrate(ids: Array) -> void:
	_fresh = ids.duplicate()
	if _burst_tween:
		_burst_tween.kill()
	_burst_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_burst_tween.tween_method(_set_burst, 0.0, 1.0, _BURST_TIME)
	_burst_tween.tween_callback(_fresh.clear)


## Where a passive is, in this control.
func place_of(id: String) -> Vector2:
	var room: Vector2 = size - Vector2.ONE * _MARGIN * 2.0
	var zoom: float = minf(room.x / maxf(_bounds.size.x, 1.0), room.y / maxf(_bounds.size.y, 1.0))
	return size / 2.0 + (_tree.get_node_by_id(id).position - _bounds.get_center()) * zoom


## The closest passive on that side of `from`, or `from`.
func neighbour_towards(from: String, direction: Vector2) -> String:
	var best: String = from
	var best_score: float = INF
	for node in _tree.nodes:
		var way: Vector2 = node.position - _tree.get_node_by_id(from).position
		var ahead: float = way.dot(direction)
		if ahead <= 0.0 or absf(way.cross(direction)) > ahead * 1.2:
			continue
		var score: float = ahead + absf(way.cross(direction)) * 2.0
		if score < best_score:
			best_score = score
			best = node.id
	return best


func id_at(point: Vector2) -> String:
	var best: String = ""
	var best_distance: float = _REACH
	for node in _tree.nodes:
		var distance: float = place_of(node.id).distance_to(point)
		if distance <= best_distance:
			best_distance = distance
			best = node.id
	return best


func _measure_bounds() -> Rect2:
	var bounds := Rect2(_tree.nodes[0].position, Vector2.ZERO)
	for node in _tree.nodes:
		bounds = bounds.expand(node.position)
	return bounds


func _measure_distances(starts: Array) -> void:
	_distances.clear()
	var furthest: float = 1.0
	for node in _tree.nodes:
		var closest: float = INF
		for id in starts:
			closest = minf(closest, _tree.get_node_by_id(id).position.distance_to(node.position))
		_distances[node.id] = closest if is_finite(closest) else 0.0
		furthest = maxf(furthest, _distances[node.id])
	for id in _distances:
		_distances[id] /= furthest


func _set_reveal(value: float) -> void:
	_reveal = value
	queue_redraw()


func _set_burst(value: float) -> void:
	_burst = value
	queue_redraw()


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _draw() -> void:
	if _tree == null:
		return
	var places: Dictionary = {}
	for node in _tree.nodes:
		places[node.id] = place_of(node.id)
	for node in _tree.nodes:
		for other in node.prerequisites:
			if places.has(other):
				_draw_link(node.id, other, places)
	for node in _tree.nodes:
		_draw_node(node, places[node.id])


## Known on both sides: a full line. On the way: bright cubes. Else dim ones.
func _draw_link(a: String, b: String, places: Dictionary) -> void:
	var seen: float = minf(_seen(a), _seen(b))
	if a in _known and b in _known:
		draw_line(places[a], places[b], Color(_accent, seen), _KNOWN_LINK)
		return
	var on_the_way: bool = _is_on_route(a, b) or _is_on_route(b, a)
	var color := Color(DesignTokens.BONE, (0.95 if on_the_way else 0.22) * seen)
	var cube := Vector2.ONE * (_LINK_CUBE + (2.0 if on_the_way else 0.0))
	var length: float = places[a].distance_to(places[b])
	for i in range(1, int(length / _LINK_GAP)):
		var at: Vector2 = places[a].move_toward(places[b], i * _LINK_GAP)
		draw_rect(Rect2((at - cube / 2.0).round(), cube), color)


## Whether the way goes from `a` to `b`, or starts at `b` next to the known `a`.
func _is_on_route(a: String, b: String) -> bool:
	var step: int = _route.find(b)
	if step == 0:
		return a in _known
	return step > 0 and _route[step - 1] == a


func _draw_node(node: PassiveNodeData, at: Vector2) -> void:
	var side: float = _SIDES[node.tier]
	if node.id in _fresh:
		side *= 1.0 + _BURST_GROWTH * (1.0 - _burst)
	elif node.id == _selected or node.id == _pointed:
		side *= 1.16
	var tile := Rect2((at - Vector2.ONE * side / 2.0).round(), Vector2.ONE * roundf(side))
	var known: bool = node.id in _known
	var on_the_way: bool = node.id in _route
	var open: bool = node.id in _open
	var seen: float = _seen(node.id)
	if node.id == _selected:
		ItemArt.draw_tile(self, tile.grow(_OUTLINE + 3.0), Color(DesignTokens.FLAME_SOFT, seen))
	var outline: Color = DesignTokens.BONE if on_the_way or open else DesignTokens.CELL_LINE
	ItemArt.draw_tile(self, tile, Color(_accent if known else outline, seen))
	if not known and not on_the_way:
		ItemArt.draw_tile(self, tile.grow(-_OUTLINE), Color(DesignTokens.INK, seen))
	var ink: Color = DesignTokens.INK if on_the_way else DesignTokens.BONE
	var strength: float = 1.0 if known or on_the_way or open else 0.5
	_Glyphs.draw(self, node, tile.grow(-side * (1.0 - _GLYPH_RATIO) / 2.0), Color(ink, strength * seen))


## The map appears around the hero's first passives, then further.
func _seen(id: String) -> float:
	return clampf(_reveal * 2.0 - _distances.get(id, 0.0), 0.0, 1.0)


# ---------------------------------------------------------------------------
# Mouse
# ---------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if _tree == null:
		return
	if event is InputEventMouseMotion:
		_point(id_at(event.position))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var id: String = id_at(event.position)
		if id.is_empty():
			return
		# The first click of the two may have been on the camp, to open this page.
		if event.double_click and id == _clicked:
			double_picked.emit(id)
		else:
			picked.emit(id)
		_clicked = id
		accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_point("")


func _point(id: String) -> void:
	if id == _pointed:
		return
	_pointed = id
	mouse_default_cursor_shape = CURSOR_ARROW if id.is_empty() else CURSOR_POINTING_HAND
	queue_redraw()
	pointed.emit(id)
