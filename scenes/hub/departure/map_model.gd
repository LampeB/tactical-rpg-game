extends MultiMeshInstance3D
## The relief map of the departure table, made of cubes: ground, river, roads
## and a small model of each place. One MultiMesh draws all of it.

const SIZE := Vector2(15.0, 9.0)
const VILLAGE := Vector2(0.46, 0.55)  ## the first town: every road starts there
const CUBE := 0.15
const _COLUMNS := 100
const _ROWS := 60
const _DEPTH := 0.45  ## thickness of the map under its lowest ground
const _SEED := 11
const _ROAD_STEPS := 48
const ROAD_POINTS := _ROAD_STEPS + 1
## Water round an island: from, to this far from its centre.
const _SHORE := 1.0
const _STRAIT_END := 1.45
const _BANK := 0.8  ## the ground rises from the water over this distance

const _GRASS := Color("567a3c")
const _WOODS := Color("3a5c34")
const _EARTH := Color("9a7347")
const _STONE := Color("77736e")
const _WATER := Color("3f78a8")
const _WOOD := Color("6b4526")
const _PLASTER := Color("d9c39a")
const _THATCH := Color("b98a3e")
const _SLATE := Color("4d5673")
const _LEAF := Color("34602f")
const _PALE_LEAF := Color("5c8a3a")
const _WHEAT := Color("d9ac45")
const _SAND := Color("c9b27c")
const _DARK := Color("1b1613")

## Models by landmark name: [function, ground colour, radius of that ground].
const LANDMARKS := {
	"village": ["_add_village", _EARTH, 0.95],
	"island": ["_add_island", _SAND, 1.0],
	"fields": ["_add_fields", _WHEAT, 0.0],
	"clearing": ["_add_clearing", _WOODS, 1.25],
	"warehouse": ["_add_warehouse", _EARTH, 0.5],
	"mine": ["_add_mine", _STONE, 1.0],
	"sewers": ["_add_sewers", _STONE, 0.45],
	"gardens": ["_add_gardens", _PALE_LEAF, 0.8],
	"ruins": ["_add_ruins", _STONE, 0.6],
	"manor": ["_add_manor", _PALE_LEAF, 0.8],
	"rubble": ["_add_rubble", _STONE, 0.55],
}

var _random := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _cubes: Array[Transform3D] = []
var _colors := PackedColorArray()
var _roads: Dictionary = {}  # Vector2i cell -> true
var _places: Array = []
var _islands: Array[Vector2] = []


func build(places: Array) -> void:
	_places = places
	_random.seed = _SEED
	_noise.seed = _SEED
	_noise.frequency = 0.22
	for place in places:
		if place.landmark == "island":
			_islands.append(to_map(place.map_position))
	for i in range(places.size()):
		for point in get_road(places[i]):
			_roads[_cell(point)] = true
			_roads[_cell(point + Vector2(CUBE, 0.0))] = true
	_add_ground()
	for i in range(places.size()):
		var place: MapLocationData = places[i]
		if LANDMARKS.has(place.landmark):
			call(LANDMARKS[place.landmark][0], _on_ground(to_map(place.map_position)))
	_add_scattered_trees()
	_emit()


## Point of the map, in metres from its centre.
static func to_map(at: Vector2) -> Vector2:
	return (at - Vector2(0.5, 0.5)) * SIZE


## The road from the village to a place, bending a little.
static func get_road(place: MapLocationData) -> PackedVector2Array:
	var from: Vector2 = to_map(VILLAGE)
	var to: Vector2 = to_map(place.map_position)
	var bend: Vector2 = (to - from).orthogonal() * 0.13
	var points := PackedVector2Array()
	for i in range(_ROAD_STEPS + 1):
		var t: float = float(i) / _ROAD_STEPS
		points.append(from.lerp(to, t) + bend * sin(t * TAU))
	return points


## The road from a town to a place, empty when they are the same. All roads
## meet at the first town.
static func get_route(from: MapLocationData, to: MapLocationData) -> PackedVector2Array:
	var points := PackedVector2Array()
	if from.map_position == to.map_position:
		return points
	if from.map_position != VILLAGE:
		points = get_road(from)
		points.reverse()
	if to.map_position != VILLAGE:
		points.append_array(get_road(to))
	return points


## Height of the ground at a point of the map.
func get_height(at: Vector2) -> float:
	var height: float = maxf(0.0, _noise.get_noise_2d(at.x, at.y)) * 0.7
	for i in range(_places.size()):
		var place: MapLocationData = _places[i]
		var far: float = at.distance_to(to_map(place.map_position))
		if place.landmark == "mine":
			height += maxf(0.0, 1.0 - at.distance_to(to_map(place.map_position) + Vector2(-0.3, -0.75)) / 1.1) * 1.3
		if far < 0.7:
			height *= far / 0.7
	var from_village: float = at.distance_to(to_map(VILLAGE))
	if from_village < 1.5:
		height *= from_village / 1.5
	for island in _islands:
		var from_island: float = at.distance_to(island)
		if from_island <= _SHORE:
			return CUBE
		height *= clampf((from_island - _STRAIT_END) / _BANK, 0.0, 1.0)
	return snappedf(height, CUBE / 2.0)


func _on_ground(at: Vector2) -> Vector3:
	return Vector3(at.x, get_height(at), at.y)


func _is_water(at: Vector2) -> bool:
	for island in _islands:
		var far: float = at.distance_to(island)
		if far > _SHORE and far < _STRAIT_END:
			return true
	return absf(at.x - 1.15 - sin(at.y * 0.75) * 0.55) < 0.3


func _cell(at: Vector2) -> Vector2i:
	return Vector2i(((at + SIZE / 2.0) / CUBE).floor())


# ---------------------------------------------------------------------------
# Ground
# ---------------------------------------------------------------------------

func _add_ground() -> void:
	for i in range(_COLUMNS * _ROWS):
		@warning_ignore("integer_division")
		var cell := Vector2i(i % _COLUMNS, i / _COLUMNS)
		var at: Vector2 = (Vector2(cell) + Vector2(0.5, 0.5)) * CUBE - SIZE / 2.0
		var top: float = get_height(at)
		var color: Color = _get_ground_color(at, top)
		if _is_water(at):
			top = 0.0 if _roads.has(cell) else -CUBE
			color = _WOOD if _roads.has(cell) else _WATER
		elif _roads.has(cell):
			color = _EARTH
		_add_block(Vector3(at.x, -_DEPTH, at.y), Vector3(CUBE, top + _DEPTH, CUBE),
			color.darkened(_random.randf() * 0.16))


func _get_ground_color(at: Vector2, height: float) -> Color:
	for i in range(_places.size()):
		var place: MapLocationData = _places[i]
		var look: Array = LANDMARKS.get(place.landmark, [])
		if not look.is_empty() and at.distance_to(to_map(place.map_position)) < look[2] * _random.randf_range(0.8, 1.1):
			return look[1]
	return _STONE if height > 0.5 else _GRASS


func _add_scattered_trees() -> void:
	for _i in range(150):
		var at := Vector2(_random.randf_range(-0.48, 0.48), _random.randf_range(-0.48, 0.48)) * SIZE
		var wooded: bool = at.x < -3.6 and at.y < 0.6 or at.y < -3.2
		if (wooded or _random.randf() < 0.3) and _is_free(at):
			_add_tree(at)


func _is_free(at: Vector2) -> bool:
	if _is_water(at) or at.distance_to(to_map(VILLAGE)) < 1.4:
		return false
	for x in range(-1, 2):
		for y in range(-1, 2):
			if _roads.has(_cell(at) + Vector2i(x, y)):
				return false
	for i in range(_places.size()):
		if at.distance_to(to_map(_places[i].map_position)) < 0.95:
			return false
	return true


# ---------------------------------------------------------------------------
# Models
# ---------------------------------------------------------------------------

func _add_village(centre: Vector3) -> void:
	for i in range(9):
		var angle: float = TAU * i / 9.0 + 0.2
		var spot := Vector3(cos(angle) * 0.95, 0, sin(angle) * 0.75)
		_add_house(centre + spot, Vector3(0.36, 0.2 + 0.1 * (i % 3), 0.3), _THATCH if i % 3 else _SLATE)
	_add_block(centre, Vector3(0.18, 0.12, 0.18), _STONE)
	_add_block(centre + Vector3(0, 0.12, 0), Vector3(0.1, 0.02, 0.1), _WATER)


## Low houses round a square open on the water, and a pier.
func _add_island(at: Vector3) -> void:
	for i in range(7):
		var angle: float = PI + PI * i / 6.0
		_add_house(at + Vector3(cos(angle) * 0.66, 0, sin(angle) * 0.6 + 0.12),
			Vector3(0.32, 0.18, 0.28), _THATCH)
	_add_block(at + Vector3(0.3, 0, 0.95), Vector3(0.14, 0.04, 0.7), _WOOD)


## A house of `size` (without its roof), its roof a stair of cubes.
func _add_house(at: Vector3, size: Vector3, roof: Color, walls: Color = _PLASTER) -> void:
	_add_block(at, size, walls)
	_add_block(at + Vector3(0, 0, size.z / 2.0), Vector3(0.09, 0.14, 0.02), _WOOD)
	for side in [-1.0, 1.0]:
		_add_block(at + Vector3(side * size.x * 0.32, size.y * 0.5, size.z / 2.0),
			Vector3(0.06, 0.06, 0.02), DesignTokens.FLAME_PALE)
	for step in range(4):
		_add_block(at + Vector3(0, size.y + step * 0.06, 0),
			Vector3(size.x + 0.08, 0.06, (size.z + 0.12) * (1.0 - step * 0.27)), roof.darkened(step * 0.05))


func _add_tree(at: Vector2, size: float = 0.0) -> void:
	var foot: Vector3 = _on_ground(at)
	var width: float = size if size > 0.0 else _random.randf_range(0.22, 0.36)
	var leaf: Color = _LEAF.lerp(_PALE_LEAF, _random.randf() * 0.7)
	_add_block(foot, Vector3(0.07, 0.16, 0.07), _WOOD)
	for step in range(3):
		var side: float = width * (1.0 - step * 0.28)
		_add_block(foot + Vector3(0, 0.13 + step * width * 0.55, 0),
			Vector3(side, width * 0.55, side), leaf.lightened(step * 0.07))


func _add_fields(at: Vector3) -> void:
	for row in range(5):
		for plot in [-1.0, 1.0]:
			_add_block(at + Vector3(plot * 0.62, 0, -0.42 + row * 0.2), Vector3(0.7, 0.09, 0.1),
				_WHEAT.darkened(0.1 * (row % 2)))
	_add_house(at + Vector3(-0.1, 0, -0.75), Vector3(0.4, 0.24, 0.3), _THATCH)


func _add_clearing(at: Vector3) -> void:
	for i in range(30):
		var angle: float = _random.randf() * TAU
		var spot: Vector2 = Vector2(at.x, at.z) + Vector2.from_angle(angle) * _random.randf_range(0.55, 1.3)
		var in_the_way: bool = _roads.has(_cell(spot)) \
			or (spot.y > at.z + 0.2 and absf(spot.x - at.x) < 0.75)  # seen from the front
		if not in_the_way and absf(spot.x) < SIZE.x * 0.48 and absf(spot.y) < SIZE.y * 0.48:
			_add_tree(spot, _random.randf_range(0.28, 0.46))
	for i in range(3):
		_add_block(at + Vector3(-0.2 + i * 0.17, 0, -0.3), Vector3(0.12, 0.1 + 0.07 * i, 0.12), _STONE)


func _add_warehouse(at: Vector3) -> void:
	_add_house(at + Vector3(0, 0, -0.25), Vector3(0.75, 0.32, 0.4), _SLATE, _WOOD.lightened(0.2))
	_add_block(at + Vector3(0.48, 0, 0.1), Vector3(0.14, 0.14, 0.14), _WOOD)
	_add_block(at + Vector3(0.34, 0, 0.2), Vector3(0.11, 0.11, 0.11), _WOOD.lightened(0.1))


func _add_mine(at: Vector3) -> void:
	var mouth: Vector3 = at + Vector3(0, 0, -0.32)
	_add_block(mouth, Vector3(0.62, 0.52, 0.3), _STONE.darkened(0.2))
	_add_block(mouth + Vector3(0, 0, 0.15), Vector3(0.3, 0.36, 0.03), _DARK)
	for side in [-0.19, 0.19]:
		_add_block(mouth + Vector3(side, 0, 0.18), Vector3(0.07, 0.4, 0.07), _WOOD)
	_add_block(mouth + Vector3(0, 0.4, 0.18), Vector3(0.52, 0.07, 0.08), _WOOD)
	_add_block(at + Vector3(0.36, 0, 0.12), Vector3(0.22, 0.13, 0.15), _WOOD.lightened(0.12))


func _add_sewers(at: Vector3) -> void:
	_add_block(at + Vector3(0, 0, -0.25), Vector3(0.8, 0.34, 0.2), _STONE)
	_add_block(at + Vector3(0, 0, -0.14), Vector3(0.32, 0.26, 0.02), _DARK)
	for i in range(3):
		_add_block(at + Vector3(-0.1 + i * 0.1, 0, -0.12), Vector3(0.025, 0.26, 0.02), _STONE.lightened(0.2))
	_add_block(at + Vector3(0, 0, 0.12), Vector3(0.26, 0.02, 0.45), _WATER.darkened(0.3))


func _add_gardens(at: Vector3) -> void:
	for side in [-1.0, 1.0]:
		_add_block(at + Vector3(side * 0.7, 0, 0), Vector3(0.1, 0.18, 1.2), _LEAF)
		_add_block(at + Vector3(side * 0.42, 0, -0.55), Vector3(0.5, 0.18, 0.1), _LEAF)
		for row in range(3):
			_add_block(at + Vector3(side * 0.38, 0, -0.25 + row * 0.28), Vector3(0.24, 0.07, 0.14),
				[DesignTokens.HERO_ACCENTS["rogue"], _WHEAT, _PLASTER][row])
	_add_block(at + Vector3(0, 0, -0.3), Vector3(0.22, 0.14, 0.22), _STONE.lightened(0.2))
	_add_block(at + Vector3(0, 0.14, -0.3), Vector3(0.14, 0.02, 0.14), _WATER)


func _add_ruins(at: Vector3) -> void:
	for i in range(7):
		var angle: float = TAU * i / 7.0
		var spot := Vector3(cos(angle) * 0.6, 0, sin(angle) * 0.5)
		_add_block(at + spot, Vector3(0.13, 0.12 + 0.12 * ((i * 3) % 4), 0.13), _STONE.lightened(0.18))
	_add_block(at + Vector3(0, 0, -0.62), Vector3(0.55, 0.42, 0.1), _STONE)
	_add_block(at + Vector3(0.4, 0, 0.35), Vector3(0.4, 0.1, 0.12), _STONE.lightened(0.1))


func _add_manor(at: Vector3) -> void:
	_add_house(at + Vector3(0, 0, -0.35), Vector3(1.0, 0.5, 0.42), _SLATE)
	for side in [-1.0, 1.0]:
		_add_house(at + Vector3(side * 0.58, 0, -0.25), Vector3(0.3, 0.68, 0.34), _SLATE)
		_add_block(at + Vector3(side * 0.32, 0, 0.42), Vector3(0.42, 0.14, 0.07), _STONE)
		_add_block(at + Vector3(side * 0.12, 0, 0.42), Vector3(0.09, 0.24, 0.09), _STONE.lightened(0.15))


func _add_rubble(at: Vector3) -> void:
	_add_block(at + Vector3(-0.26, 0, -0.22), Vector3(0.3, 0.62, 0.3), _PLASTER.darkened(0.15))
	_add_block(at + Vector3(0.05, 0, -0.26), Vector3(0.32, 0.36, 0.2), _PLASTER.darkened(0.25))
	for _i in range(16):
		var side: float = _random.randf_range(0.07, 0.17)
		_add_block(at + Vector3(_random.randf_range(-0.1, 0.55), 0, _random.randf_range(-0.2, 0.3)),
			Vector3(side, side * _random.randf_range(0.6, 1.4), side),
			[_PLASTER.darkened(0.3), _WOOD, _STONE][_random.randi() % 3])


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

## A block standing on `foot`.
func _add_block(foot: Vector3, size: Vector3, color: Color) -> void:
	_cubes.append(Transform3D(Basis.from_scale(size), foot + Vector3(0, size.y / 2.0, 0)))
	_colors.append(color)


func _emit() -> void:
	var material := StandardMaterial3D.new()
	material.roughness = 1.0
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	var cube := BoxMesh.new()
	cube.material = material
	var cubes := MultiMesh.new()
	cubes.transform_format = MultiMesh.TRANSFORM_3D
	cubes.use_colors = true
	cubes.mesh = cube
	cubes.instance_count = _cubes.size()
	for i in range(_cubes.size()):
		cubes.set_instance_transform(i, _cubes[i])
		cubes.set_instance_color(i, _colors[i])
	multimesh = cubes
	_cubes.clear()
	_colors.clear()
