class_name VoxelFlame
extends RefCounted
## Makes the fires of the VoxelGen pieces burn: their still flames (the glowing surface of
## the model) are replaced by a grid of cubes that the shader lights and puts out. All in the
## shader: no script runs per flame, and a piece can still be drawn in a MultiMesh.

## The pieces whose glow is a flame (elsewhere it is an orb, a rune, an ember; the candles of
## the lectern and the altar stay still).
const PIECES: Array[String] = ["torch", "chandelier", "campfire", "candles", "lamp_post"]
## Glowing voxels closer than this belong to the same flame, seen from above.
const SAME_FLAME := 0.12
const SAME_CAMPFIRE := 0.5
## A flame flickers a little wider and higher than the still one it replaces.
const WIDER := 1.05
const HIGHER := 1.35
const MIN_RADIUS := 0.03
const MIN_HEIGHT := 0.1
## Side of a cube: a voxel of the kit, finer for a candle.
const CUBE := 0.03125
const FINE_CUBE := 0.02
const FINE_UNDER := 0.045
## From the tip to the heart.
const TONES: Array[Color] = [Color("ff5a14"), Color("ff8a1e"), Color("ffc040"), Color("fff0a0")]
const SPARKS := 26
const SPARK_REACH := 1.6

const _SHADER: Shader = preload("res://assets/shaders/voxel_flame.gdshader")
const _CORNERS: Array[Vector3] = [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(-1, 1, -1),
	Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)]
const _FACES: Array[int] = [0, 1, 2, 0, 2, 3, 5, 4, 7, 5, 7, 6, 4, 0, 3, 4, 3, 7, 1, 5, 6, 1, 6, 2, 3, 2, 6, 3, 6, 7, 4, 5, 1, 4, 1, 0]

static var _lit: Dictionary = {}
static var _material: ShaderMaterial = null


## Makes the flames of a placed piece burn; a campfire also throws sparks.
static func light_piece(piece: String, node: Node3D) -> void:
	if piece not in PIECES:
		return
	var meshes: Array[Node] = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	for i in range(meshes.size()):
		var inst: MeshInstance3D = meshes[i]
		inst.mesh = light_mesh(piece, inst.mesh)
	if piece == "campfire":
		node.add_child(_sparks())


## The mesh with living flames in place of its glowing surface (made once per mesh), or the
## same mesh when it has none.
static func light_mesh(piece: String, mesh: Mesh) -> Mesh:
	if mesh == null or piece not in PIECES:
		return mesh
	if not _lit.has(mesh):
		_lit[mesh] = _replace_glow(mesh, SAME_CAMPFIRE if piece == "campfire" else SAME_FLAME)
	return _lit[mesh]


static func _glows(mesh: Mesh, surface: int) -> bool:
	var standard: StandardMaterial3D = mesh.surface_get_material(surface) as StandardMaterial3D
	return standard != null and standard.emission_enabled


static func _replace_glow(mesh: Mesh, same: float) -> Mesh:
	if not range(mesh.get_surface_count()).any(func(i: int) -> bool: return _glows(mesh, i)):
		return mesh
	var out := ArrayMesh.new()
	var flames: Array[AABB] = []
	for i in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(i)
		if _glows(mesh, i):
			flames.append_array(_clusters(arrays[Mesh.ARRAY_VERTEX], same))
			continue
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(i))
	_add_flames(out, flames)
	return out


## Bounds of each group of glowing voxels: the candles of a chandelier are apart.
static func _clusters(points: PackedVector3Array, same: float) -> Array[AABB]:
	var firsts: Array[Vector2] = []
	var boxes: Array[AABB] = []
	for p in points:
		var at := Vector2(p.x, p.z)
		var found: int = -1
		for i in range(firsts.size()):
			if firsts[i].distance_to(at) < same:
				found = i
				break
		if found < 0:
			firsts.append(at)
			boxes.append(AABB(p, Vector3.ZERO))
		else:
			boxes[found] = boxes[found].expand(p)
	return boxes


static func _add_flames(out: ArrayMesh, flames: Array[AABB]) -> void:
	var points := PackedVector3Array()
	var plan := PackedVector2Array()
	var rise := PackedVector2Array()
	var sizes := PackedFloat32Array()
	var faces := PackedInt32Array()
	for i in range(flames.size()):
		var box: AABB = flames[i]
		var half: float = maxf(box.size.x, box.size.z) / 2.0
		var radius: float = maxf(half * WIDER, MIN_RADIUS)
		var height: float = maxf(box.size.y * HIGHER, MIN_HEIGHT)
		var cube: float = CUBE if half > FINE_UNDER else FINE_CUBE
		var foot := Vector3(box.get_center().x, box.position.y, box.get_center().z)
		for cell in _cells(radius, height, cube):
			var first: int = points.size()
			for corner in _CORNERS:
				points.append(foot + cell + corner * cube / 2.0)
				plan.append(Vector2(cell.x, cell.z))
				rise.append(Vector2(cell.y, i * 1.7))
				sizes.append_array([radius, height])
			for f in _FACES:
				faces.append(first + f)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = plan
	arrays[Mesh.ARRAY_TEX_UV2] = rise
	arrays[Mesh.ARRAY_CUSTOM0] = sizes
	arrays[Mesh.ARRAY_INDEX] = faces
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	out.surface_set_material(out.get_surface_count() - 1, _flame_material())


## Every cube a flame of this size may light: a cone that opens upwards, for its sway.
static func _cells(radius: float, height: float, cube: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var reach: int = ceili(radius * 1.9 / cube)
	for y in range(ceili(height * 1.25 / cube)):
		for x in range(-reach, reach + 1):
			for z in range(-reach, reach + 1):
				var cell := Vector3(x, y + 0.5, z) * cube
				if Vector2(cell.x, cell.z).length() < radius * (1.1 + 0.8 * cell.y / height):
					out.append(cell)
	return out


static func _flame_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = _SHADER
		_material.set_shader_parameter("tones", PackedColorArray(TONES))
	return _material


static func _sparks() -> CPUParticles3D:
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 0.016
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(2.6, 1.2, 0.35)
	box.material = mat
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	var sparks := CPUParticles3D.new()
	sparks.name = "Sparks"
	sparks.mesh = box
	sparks.amount = SPARKS
	sparks.lifetime = 1.7
	sparks.preprocess = 2.0
	sparks.randomness = 1.0
	sparks.position.y = 0.15
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.18
	sparks.direction = Vector3.UP
	sparks.spread = 22.0
	sparks.gravity = Vector3(0.1, 0.35, 0.0)
	sparks.initial_velocity_min = SPARK_REACH * 0.3
	sparks.initial_velocity_max = SPARK_REACH * 0.8
	sparks.scale_amount_curve = shrink
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sparks
