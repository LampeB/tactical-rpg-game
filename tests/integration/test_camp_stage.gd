extends GutTest
## CampStage: the camp of the menus seen through the long lens.

var _stage: CampStage


func before_each() -> void:
	GameManager.new_game()
	_stage = CampStage.new()
	_stage.size = Vector2(1920, 1080)
	add_child_autofree(_stage)
	_stage.set_squad(GameManager.party.squad)


func _get_down() -> float:
	return -_stage._camera.rotation_degrees.x


func test_the_camp_is_seen_through_the_long_lens_from_higher() -> void:
	for shot in [CampStage.WIDE, CampStage.FAR, CampStage.BETWEEN, CampStage.BETWEEN_WIDE, "mage"]:
		_stage.cut(shot)
		assert_almost_eq(_get_down(), 25.0, 0.1, shot)
		assert_almost_eq(_stage._camera.fov, CampStage._LENS_FOV, 0.01)
	assert_true(_stage._blur.dof_blur_far_enabled and _stage._blur.dof_blur_near_enabled)
	assert_eq(_stage._viewport.msaa_3d, Viewport.MSAA_DISABLED, "MSAA would blur everything")


func test_what_is_looked_at_keeps_its_size_and_is_sharp() -> void:
	_stage.cut(CampStage.WIDE)
	var shot: Array = CampStage._SHOTS[CampStage.WIDE]
	var before: float = shot[0].distance_to(shot[1]) * tan(deg_to_rad(shot[2]) / 2.0)
	var away: float = _stage._camera.position.distance_to(shot[1])
	assert_almost_eq(away * tan(deg_to_rad(_stage._camera.fov) / 2.0), before, 0.01)
	assert_between(away, _stage._blur.dof_blur_near_distance, _stage._blur.dof_blur_far_distance)


func test_the_whole_squad_is_drawn_and_sharp_around_the_fire() -> void:
	for shot in [CampStage.WIDE, CampStage.BETWEEN, CampStage.BETWEEN_WIDE]:
		_stage.cut(shot)
		for id in GameManager.party.squad:
			var hero: Node3D = _stage._heroes[id]
			assert_true(hero.visible)
			var chest: Vector3 = hero.position + Vector3.UP
			var depth: float = -(chest * _stage._camera.transform).z
			assert_between(depth, _stage._blur.dof_blur_near_distance,
				_stage._blur.dof_blur_far_distance, "%s in %s" % [id, shot])


func test_the_ground_is_never_cut_at_the_bottom_of_the_picture() -> void:
	for shot in CampStage._SHOTS:
		_stage.cut(shot)
		var lens: Camera3D = _stage._camera
		var bottom: float = deg_to_rad(_get_down() + CampStage._LENS_FOV / 2.0)
		var depth: float = lens.position.y / sin(bottom) * cos(deg_to_rad(CampStage._LENS_FOV) / 2.0)
		assert_gt(depth, lens.near, shot)


func test_a_stall_is_seen_from_low_without_the_squad_in_front() -> void:
	_stage.set_counter(CampStage.MERCHANT)
	_stage.cut(CampStage.COUNTER)
	assert_lt(_get_down(), 5.0, "the roof would hide the keeper")
	for id in GameManager.party.squad:
		assert_false(_stage._heroes[id].visible)
	_stage.go("warrior", 0.1)
	await wait_seconds(0.3)
	assert_true(_stage._heroes["warrior"].visible)
	assert_almost_eq(_get_down(), 25.0, 1.5)


func test_the_names_stand_over_the_heads() -> void:
	_stage.cut(CampStage.WIDE)
	for id in GameManager.party.squad:
		var feet: Vector2 = _stage._camera.unproject_position(_stage._heroes[id].position)
		var above: Vector2 = _stage.above_head(id)
		assert_lt(above.y, feet.y)
		assert_almost_eq(above.x, feet.x, 40.0)
