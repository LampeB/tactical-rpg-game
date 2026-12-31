extends GutTest
## VoxelSurfaces: metal, leather, cloth... of the VoxelGen models, their glow and their fade.

const KAEL := "res://assets/voxelgen/characters/hero_warrior.glb"
const GOBLIN := "res://assets/voxelgen/enemies/goblin.glb"


func _get_materials(model: Node3D) -> Array[Material]:
	var materials: Array[Material] = []
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		# hair, clothes, faces and the string hand have their colours in their vertices
		if mesh.name.begins_with("loose_") or mesh.name.begins_with("face_") or mesh.name == "hook_r":
			continue
		for i in range(mesh.mesh.get_surface_count()):
			materials.append(mesh.get_active_material(i))
	return materials


func test_characters_get_their_surfaces() -> void:
	for path in [KAEL, GOBLIN]:
		var model: Node3D = autofree(VoxelGenModel.instantiate(path))
		var surfaced: int = 0
		for material in _get_materials(model):
			if material is ShaderMaterial:
				assert_not_null(material.get_shader_parameter("albedo_tex"), path)
				surfaced += 1
			else:
				assert_true((material as StandardMaterial3D).emission_enabled, "only what glows is left")
		assert_gt(surfaced, 0, path)


func test_metal_shines_and_cloth_does_not() -> void:
	var model: Node3D = autofree(VoxelGenModel.instantiate(KAEL))
	var material: ShaderMaterial = _get_materials(model)[0]
	var names: Array = VoxelSurfaces._TABLE.data["surfaces"].map(func(s: Dictionary) -> String: return s["name"])
	var metal: int = names.find("metal")
	var cloth: int = names.find("cloth")
	var roughness: PackedFloat32Array = material.get_shader_parameter("surf_roughness")
	var metallic: PackedFloat32Array = material.get_shader_parameter("surf_metallic")
	var grain: PackedInt32Array = material.get_shader_parameter("surf_grain")
	assert_lt(roughness[metal], roughness[cloth] - 0.3)
	assert_gt(metallic[metal], 0.4)
	assert_eq(metallic[cloth], 0.0)
	assert_ne(grain[metal], grain[cloth])


func test_the_table_says_what_the_models_say() -> void:
	## The ids are written in every model: a table in another order would turn cloth into metal.
	var table: Array = VoxelSurfaces._TABLE.data["surfaces"]
	for folder in ["characters", "enemies", "weapons", "armor"]:
		var path: String = "res://assets/voxelgen/%s/" % folder
		for file in ResourceLoader.list_directory(path):
			if not file.ends_with(".glb"):
				continue
			var model: Node3D = (load(path + file) as PackedScene).instantiate()
			var surfaces: Array = []
			for node in [model] + model.find_children("*", "", true, false):
				var extras: Variant = node.get_meta("extras", {})
				if extras is Dictionary and extras.has("voxelgen"):
					surfaces = extras["voxelgen"]["surfaces"]
			model.free()
			assert_gt(surfaces.size(), 0, "%s lists its surfaces" % file)
			var wrong: Array = surfaces.filter(func(surface: Dictionary) -> bool:
				return table[int(surface["id"])]["name"] != surface["name"])
			assert_eq(wrong, [], file)


func test_every_grain_is_known() -> void:
	for surface: Dictionary in VoxelSurfaces._TABLE.data["surfaces"]:
		if surface.has("grain"):
			assert_true(VoxelSurfaces._GRAINS.has(surface["grain"]), surface["name"])


func test_glow_and_fade_work_on_both_kinds_of_material() -> void:
	var model: Node3D = autofree(VoxelGenModel.instantiate(KAEL))
	var surfaced: ShaderMaterial = _get_materials(model)[0].duplicate()
	VoxelSurfaces.set_glow(surfaced, Color.RED, 0.5)
	assert_eq(surfaced.get_shader_parameter("glow_energy"), 0.5)
	assert_eq(surfaced.get_shader_parameter("glow_color"), Vector3(1, 0, 0))
	VoxelSurfaces.set_glow(surfaced, Color.BLACK, 0.0)
	assert_eq(surfaced.get_shader_parameter("glow_energy"), 0.0)
	var standard := StandardMaterial3D.new()
	VoxelSurfaces.set_glow(standard, Color.RED, 0.5)
	assert_true(standard.emission_enabled)
	for material: Material in [surfaced, standard]:
		VoxelSurfaces.set_fade(material, 0.75)
	assert_eq(surfaced.get_shader_parameter("fade"), 0.75)
	assert_almost_eq(standard.albedo_color.a, 0.25, 0.001)
	assert_eq(surfaced.shader, VoxelSurfaces._FADE_SHADER)
	assert_not_null(surfaced.get_shader_parameter("albedo_tex"), "the texture stays")
