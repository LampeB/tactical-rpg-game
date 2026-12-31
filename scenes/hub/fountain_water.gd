class_name FountainWater
extends Node3D
## The moving water of `fountain.glb`: three basins in voxel columns, the jets and their
## splashes, and a picture of the square for the water to mirror. The shaders move
## everything: no script runs per frame. Always the same.

## The basins of the model: level of the water, radius (to the flats of the octagon for the
## large one), side of a column.
const POOL_LEVEL := 0.46
const POOL_RADIUS := 1.64
const POOL_AXIS := 0.15
const BOWL_LEVEL := 1.46
const BOWL_RADIUS := 0.8
const CUP_LEVEL := 2.18
const CUP_RADIUS := 0.36
const TOP := 2.62
const COLUMN := 0.04
const DROP := 0.025

const GRAVITY := 9.8
## As in fountain_jet.gdshader.
const SPEED_SCALE := 16.0
const LIFE_SCALE := 4.0

const DEEP := Color("2c5a64")
const CLEAR := Color("6a9ca3")
const FOAM := Color("f2fbfa")
const SPRAY: Array[Color] = [Color("8fc3c8"), Color("c3e2e4"), Color("f2fbfa")]

## As in fountain_water.gdshader.
const MAX_HITS := 24

## Render layer of the whole fountain, water and stone: the only thing the reflection probe
## acts on, and what it leaves out of its picture.
const WATER_LAYER := 1 << 11
## Around the square, up to the house fronts: the mirrored houses stand where they are.
const PROBE_SIZE := Vector3(24.0, 18.0, 24.0)
const PROBE_HEIGHT := 8.5
const PROBE_EYE := 1.1

const _WATER_SHADER: Shader = preload("res://assets/shaders/fountain_water.gdshader")
const _JET_SHADER: Shader = preload("res://assets/shaders/fountain_jet.gdshader")

var _rng := RandomNumberGenerator.new()
## One entry per drop: [where it leaves from, CUSTOM, COLOR] of fountain_jet.gdshader.
var _drops: Array = []


## Replaces the still water of a placed `fountain.glb`.
static func fill(fountain: Node3D) -> void:
	var meshes: Array[Node] = fountain.find_children("*", "MeshInstance3D", true, false)
	if fountain is MeshInstance3D:
		meshes.append(fountain)
	for i in range(meshes.size()):
		var part: MeshInstance3D = meshes[i]
		part.layers = WATER_LAYER
		if part.name == &"water":
			part.visible = false
	fountain.add_child(FountainWater.new())


func _init() -> void:
	name = "FountainWater"
	_rng.seed = 3
	var pool_hits: Array[Vector4] = []
	var bowl_hits: Array[Vector4] = []
	# eight jets from the rim of the pool, towards the middle
	for i in range(8):
		var out: Vector3 = _around(i + 0.5, 8)
		_add_jet(out * 1.6 + Vector3.UP * 0.56, out * -0.95 + Vector3.UP * 3.2, 0.69, 130, 1.25, 0.14)
		_add_splash(out * 0.95 + Vector3.UP * (POOL_LEVEL + 0.02), 46, 1.0)
		pool_hits.append(Vector4(out.x * 0.95, out.z * 0.95, 0.9, i))
	# the bowl spills into the pool
	for i in range(14):
		var out: Vector3 = _around(i, 14)
		_add_jet(out * 0.94 + Vector3.UP * 1.55, out * 0.35, 0.47, 70, 1.2, 0.12)
		_add_splash(out * 1.1 + Vector3.UP * (POOL_LEVEL + 0.02), 22, 0.75)
		if i % 2 == 0:
			pool_hits.append(Vector4(out.x * 1.1, out.z * 1.1, 0.5, i * 2.0))
	# the cup spills into the bowl
	for i in range(8):
		var out: Vector3 = _around(i + 0.25, 8)
		_add_jet(out * 0.45 + Vector3.UP * 2.27, out * 0.25, 0.4, 44, 1.1, 0.1)
		_add_splash(out * 0.56 + Vector3.UP * (BOWL_LEVEL + 0.02), 14, 0.6)
		bowl_hits.append(Vector4(out.x * 0.56, out.z * 0.56, 0.5, i))
	# the jet at the top falls back into the cup
	_add_jet(Vector3.UP * TOP, Vector3.UP * 3.7, 0.86, 420, 1.5, 0.6)
	_add_splash(Vector3.UP * (CUP_LEVEL + 0.04), 50, 0.8)
	add_child(_make_drops())
	add_child(_make_basin(POOL_LEVEL, _pool_columns(), pool_hits))
	add_child(_make_basin(BOWL_LEVEL, _round_columns(BOWL_RADIUS), bowl_hits))
	add_child(_make_basin(CUP_LEVEL, _round_columns(CUP_RADIUS),
		[Vector4(0.1, 0.0, 0.6, 0.0), Vector4(-0.12, 0.1, 0.6, 2.0)] as Array[Vector4]))
	add_child(_make_probe())


static func _around(i: float, count: int) -> Vector3:
	var angle: float = TAU * i / count
	return Vector3(cos(angle), 0.0, sin(angle))


## Drops that leave `from` one after the other at `speed` (metres per second), each for
## `life` seconds.
func _add_jet(from: Vector3, speed: Vector3, life: float, count: int, size: float, spread: float) -> void:
	var coded: Vector3 = speed / SPEED_SCALE + Vector3.ONE * 0.5
	for i in range(count):
		var custom := Color((i + _rng.randf()) / count, size * _rng.randf_range(0.7, 1.2), _rng.randf(), spread)
		_drops.append([from, custom, Color(coded.x, coded.y, coded.z, life / LIFE_SCALE)])


## Drops thrown up in a ring where a jet lands.
func _add_splash(at: Vector3, count: int, force: float) -> void:
	for i in range(count):
		var up: float = _rng.randf_range(0.8, 2.6) * force
		var speed: Vector3 = _around(_rng.randf(), 1) * _rng.randf_range(0.3, 1.1) * force + Vector3.UP * up
		_add_jet(at, speed, 2.0 * up / GRAVITY + 0.03, 1, _rng.randf_range(0.5, 1.1), 0.5)


func _make_drops() -> MultiMeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = _JET_SHADER
	mat.set_shader_parameter("voxel", DROP)
	mat.set_shader_parameter("gravity", GRAVITY)
	mat.set_shader_parameter("tones", PackedColorArray(SPRAY))
	var many: MultiMesh = _multimesh(Vector3.ONE * DROP, mat, _drops.size(), true)
	for i in range(_drops.size()):
		var drop: Array = _drops[i]
		many.set_instance_transform(i, Transform3D(Basis(), drop[0]))
		many.set_instance_custom_data(i, drop[1])
		many.set_instance_color(i, drop[2])
	_drops.clear()
	return _instance("Jets", many)


func _make_basin(level: float, columns: PackedVector2Array, hits: Array[Vector4]) -> MultiMeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = _WATER_SHADER
	var places := PackedVector4Array(hits)
	assert(hits.size() <= MAX_HITS, "[FountainWater] a basin has at most %d hits" % MAX_HITS)
	places.resize(MAX_HITS)
	mat.set_shader_parameter("hits", places)
	mat.set_shader_parameter("hit_count", hits.size())
	mat.set_shader_parameter("voxel", COLUMN)
	mat.set_shader_parameter("deep", DEEP)
	mat.set_shader_parameter("clear", CLEAR)
	mat.set_shader_parameter("foam_color", FOAM)
	var many: MultiMesh = _multimesh(Vector3(COLUMN, COLUMN * 2.0, COLUMN), mat, columns.size(), false)
	for i in range(columns.size()):
		var at: Vector2 = columns[i]
		many.set_instance_transform(i, Transform3D(Basis(), Vector3(at.x, level - COLUMN, at.y)))
		many.set_instance_custom_data(i, Color(at.x, at.y, 0.0))
	var basin: MultiMeshInstance3D = _instance("Basin", many)
	basin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return basin


## The pool is an octagon, with the foot of the fountain in its middle.
static func _pool_columns() -> PackedVector2Array:
	var out := PackedVector2Array()
	for at in _round_columns(POOL_RADIUS / cos(PI / 8.0)):
		var off_flat: float = fposmod(at.angle() + PI / 8.0, PI / 4.0) - PI / 8.0
		if at.length() * cos(off_flat) < POOL_RADIUS and at.length() > POOL_AXIS:
			out.append(at)
	return out


static func _round_columns(radius: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var reach: int = ceili(radius / COLUMN)
	for x in range(-reach, reach):
		for z in range(-reach, reach):
			var at: Vector2 = Vector2(x + 0.5, z + 0.5) * COLUMN
			if at.length() < radius:
				out.append(at)
	return out


static func _multimesh(size: Vector3, mat: Material, count: int, colored: bool) -> MultiMesh:
	var box := BoxMesh.new()
	box.size = size
	box.material = mat
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.use_colors = colored
	many.mesh = box
	many.instance_count = count
	return many


static func _instance(label: String, many: MultiMesh) -> MultiMeshInstance3D:
	var inst := MultiMeshInstance3D.new()
	inst.name = label
	inst.multimesh = many
	inst.layers = WATER_LAYER
	# the shader moves the cubes: their own bounds would be wrong
	inst.custom_aabb = AABB(Vector3(-2.5, 0.0, -2.5), Vector3(5.0, 4.0, 5.0))
	return inst


## What the water mirrors: the square without the fountain, taken once.
static func _make_probe() -> ReflectionProbe:
	var probe := ReflectionProbe.new()
	probe.size = PROBE_SIZE
	probe.position.y = PROBE_HEIGHT
	probe.origin_offset.y = PROBE_EYE - PROBE_HEIGHT
	probe.box_projection = true
	probe.max_distance = 60.0
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	probe.cull_mask = 1
	probe.reflection_mask = WATER_LAYER
	return probe
