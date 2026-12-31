extends GutTest
## The light that draws an edge around the bodies in a dungeon.

const BodyRimLight = preload("res://scenes/dungeon_world/body_rim_light.gd")


func _light() -> DirectionalLight3D:
	var light: DirectionalLight3D = BodyRimLight.new()
	add_child_autofree(light)
	return light


func test_it_shines_from_behind_the_bodies_and_above() -> void:
	var light: DirectionalLight3D = _light()
	for yaw in [0.0, 1.0, PI, -2.0]:
		var camera := Basis.from_euler(Vector3(-0.4, yaw, 0.0))
		light.follow(camera)
		var shines: Vector3 = -light.global_basis.z
		assert_lt(shines.dot(-camera.z), 0.0, "towards the camera, yaw %.1f" % yaw)
		assert_lt(shines.y, 0.0, "from above")


func test_a_camera_looking_straight_down_still_has_a_heading() -> void:
	var light: DirectionalLight3D = _light()
	light.follow(Basis.from_euler(Vector3(-PI / 2.0, 0.5, 0.0)))
	assert_true(light.global_basis.is_finite())
	assert_lt(-light.global_basis.z.y, 0.0)


func test_it_lights_the_bodies_only() -> void:
	assert_eq(_light().light_cull_mask, VoxelSurfaces.BODY_LAYER)
	var model: Node3D = VoxelGenModel.instantiate("res://assets/voxelgen/characters/hero_warrior.glb")
	autofree(model)
	var weapon: Node3D = autofree(HeroGear.make_weapon("sword"))
	for body: Node3D in [model, weapon]:
		for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
			assert_eq(mesh.layers, 1 | VoxelSurfaces.BODY_LAYER, String(mesh.name))
