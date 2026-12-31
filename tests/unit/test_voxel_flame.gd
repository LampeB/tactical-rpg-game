extends GutTest
## VoxelFlame: the still flames of the kit pieces become grids of cubes for the shader.

const RoomScript = preload("res://scenes/dungeon_world/room_instance.gd")
const KIT := "res://assets/voxelgen/kit/%s.glb"
const VILLAGE := "res://assets/voxelgen/village/%s.glb"
## Triangles the flames of one piece may add; a room has about ten torches.
const MOST_TRIANGLES := {"torch": 10000, "chandelier": 20000, "campfire": 80000, "candles": 20000, "lamp_post": 15000}


func test_every_fire_piece_burns() -> void:
	for piece in VoxelFlame.PIECES:
		var node: Node3D = _piece(piece)
		VoxelFlame.light_piece(piece, node)
		var flames: Array[Array] = _surfaces(node, true)
		assert_eq(flames.size(), 1, "%s has one surface of flames" % piece)
		assert_eq(_glowing(node), 0, "the still flame of %s is gone" % piece)
		var triangles: int = 0
		for i in range(flames.size()):
			triangles += (flames[i][Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		assert_between(triangles, 100, int(MOST_TRIANGLES[piece]), "%s: %d triangles" % [piece, triangles])


func test_a_chandelier_has_a_flame_per_candle() -> void:
	var node: Node3D = _piece("chandelier")
	VoxelFlame.light_piece("chandelier", node)
	var seeds: Dictionary = {}
	var flames: Array[Array] = _surfaces(node, true)
	for i in range(flames.size()):
		for uv in (flames[i][Mesh.ARRAY_TEX_UV2] as PackedVector2Array):
			seeds[uv.y] = true
	assert_eq(seeds.size(), 8)


func test_only_the_campfire_throws_sparks() -> void:
	for piece in VoxelFlame.PIECES:
		var node: Node3D = _piece(piece)
		VoxelFlame.light_piece(piece, node)
		assert_eq(node.has_node("Sparks"), piece == "campfire", piece)


func test_a_glow_that_is_not_a_fire_stays() -> void:
	var node: Node3D = _piece("rune_disc")
	var before: int = _glowing(node)
	assert_gt(before, 0)
	VoxelFlame.light_piece("rune_disc", node)
	assert_eq(_glowing(node), before)


func test_a_mesh_is_lit_once() -> void:
	var mesh: Mesh = RoomScript.kit_mesh("torch")
	assert_eq(VoxelFlame.light_mesh("torch", mesh), mesh, "an already burning mesh is left alone")
	assert_eq(RoomScript.kit_mesh("torch"), mesh)


func test_the_light_of_a_fire_flickers_around_its_strength() -> void:
	var light := FireLight.new()
	light.strength = 2.0
	add_child_autofree(light)
	var least: float = INF
	var most: float = 0.0
	for i in range(300):
		light._process(1.0 / 60.0)
		least = minf(least, light.light_energy)
		most = maxf(most, light.light_energy)
	assert_between(least, 1.4, 1.95)
	assert_between(most, 2.05, 2.6)


func _piece(piece: String) -> Node3D:
	var path: String = (KIT if ResourceLoader.exists(KIT % piece) else VILLAGE) % piece
	return autofree((load(path) as PackedScene).instantiate())


func _meshes(node: Node3D) -> Array[Node]:
	var out: Array[Node] = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		out.append(node)
	return out


func _surfaces(node: Node3D, burning: bool) -> Array[Array]:
	var out: Array[Array] = []
	for inst: MeshInstance3D in _meshes(node):
		for i in range(inst.mesh.get_surface_count()):
			if (inst.mesh.surface_get_material(i) is ShaderMaterial) == burning:
				out.append(inst.mesh.surface_get_arrays(i))
	return out


func _glowing(node: Node3D) -> int:
	var count: int = 0
	for inst: MeshInstance3D in _meshes(node):
		for i in range(inst.mesh.get_surface_count()):
			var mat: StandardMaterial3D = inst.mesh.surface_get_material(i) as StandardMaterial3D
			if mat != null and mat.emission_enabled:
				count += 1
	return count
