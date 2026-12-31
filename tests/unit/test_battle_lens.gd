extends GutTest
## BattleLens: the long lens takes the shots of the fight's camera from further back.

const _ORCHESTRATOR := preload("res://scripts/systems/combat/combat_orchestrator.gd")
const _FAR_OFF := Vector3(0.0, 0.0, -30.0)

var _source: Camera3D
var _lens: BattleLens
var _fighter: Node3D
var _fighters: Array[Node3D] = []


func before_each() -> void:
	_source = Camera3D.new()
	_source.fov = 45.0
	add_child_autofree(_source)
	_source.look_at_from_position(Vector3(0.0, 1.5, 4.0), Vector3(0.0, 1.0, 0.0))
	_source.make_current()
	_fighter = Node3D.new()
	add_child_autofree(_fighter)
	_fighters = [_fighter]
	_lens = BattleLens.new()
	add_child_autofree(_lens)


func _get_fighters() -> Array[Node3D]:
	return _fighters


func _start(blend_time: float = 0.0) -> void:
	_lens.start(_source, _get_fighters, blend_time)
	_lens._process(0.1)


## Height of a fighter of 2 m on the screen of `camera`, in pixels.
func _measure(camera: Camera3D) -> float:
	var feet: Vector2 = camera.unproject_position(_fighter.global_position)
	return feet.distance_to(camera.unproject_position(_fighter.global_position + Vector3.UP * 2.0))


func test_it_starts_on_the_shot_of_the_source() -> void:
	_lens.start(_source, _get_fighters, 2.0)
	assert_true(_lens.current)
	assert_almost_eq(_lens.global_position, _source.global_position, Vector3.ONE * 0.001)
	assert_almost_eq(_lens.fov, _source.fov, 0.01)
	assert_eq(_lens._blur.dof_blur_amount, 0.0)


func test_the_fighter_keeps_its_size_through_the_long_lens() -> void:
	_start()
	assert_lt(_lens.fov, 14.0)
	assert_gt(_lens.global_position.distance_to(_fighter.global_position), 10.0)
	assert_almost_eq(_measure(_lens) / _measure(_source), 1.0, 0.1)


func test_the_fighter_keeps_its_size_while_the_lens_changes() -> void:
	_lens.start(_source, _get_fighters, 2.0)
	_lens._process(1.0)
	assert_between(_lens.fov, 20.0, 35.0)
	assert_almost_eq(_measure(_lens) / _measure(_source), 1.0, 0.1)


func test_it_says_where_it_stands_on_each_frame() -> void:
	_start()
	watch_signals(_lens)
	_source.global_position += Vector3(0.5, 0.0, 0.0)
	_lens._process(0.1)
	assert_signal_emitted_with_parameters(_lens, "placed", [_lens.global_position])


func test_it_leaves_when_the_fight_is_gone() -> void:
	var fight: Node = _ORCHESTRATOR.new()
	_lens.start(_source, fight.get_fighter_models, 0.0)
	fight.free()
	_lens._process(0.1)
	assert_true(_source.current)
	assert_true(_lens.is_queued_for_deletion())


func test_the_fighter_is_sharp_and_the_back_of_the_room_is_not() -> void:
	_start()
	var away: float = _lens.global_position.distance_to(_fighter.global_position)
	assert_lt(_lens._blur.dof_blur_near_distance, away)
	assert_gt(_lens._blur.dof_blur_far_distance, away)
	assert_lt(_lens._blur.dof_blur_far_distance, _lens.global_position.distance_to(_FAR_OFF))


func test_every_fighter_is_sharp_in_a_shot_of_the_whole_battlefield() -> void:
	_source.look_at_from_position(Vector3(0.0, 6.0, 9.0), Vector3(0.0, 0.0, -2.0))
	var foe := Node3D.new()
	add_child_autofree(foe)
	foe.global_position = Vector3(1.0, 0.0, -10.0)
	_fighters.append(foe)
	_start()
	for fighter in _fighters:
		var depth: float = -(fighter.global_position * _lens.global_transform).z
		assert_between(depth, _lens._blur.dof_blur_near_distance, _lens._blur.dof_blur_far_distance)


func test_it_looks_further_down_than_the_source() -> void:
	_start()
	assert_almost_eq(_source.global_rotation.x - _lens.global_rotation.x, BattleLens.TILT, 0.001)
	assert_almost_eq(_lens.global_rotation.y, _source.global_rotation.y, 0.001)


func test_a_shot_from_below_does_not_go_under_the_floor() -> void:
	_source.look_at_from_position(Vector3(0.0, 0.3, 3.0), Vector3(0.0, 1.4, 0.0))
	_start()
	assert_almost_eq(-_lens.global_rotation.x, BattleLens.LOWEST, 0.001)
	assert_gt(_lens.global_position.y, 0.5)


func test_a_shot_from_above_is_not_tipped_over() -> void:
	for degrees in [60.0, 80.0]:
		var from := Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(degrees)), Vector3.ZERO)
		var pose: Transform3D = BattleLens.get_pose(from, 5.0, 30.0, 1.0)
		assert_almost_eq(-rad_to_deg(pose.basis.get_euler().x), maxf(degrees, 70.0), 0.01)


func test_the_shake_goes_through() -> void:
	_source.h_offset = 0.1
	_source.v_offset = -0.2
	_start()
	assert_eq(Vector2(_lens.h_offset, _lens.v_offset), Vector2(0.1, -0.2))


func test_without_a_fighter_in_front_it_keeps_its_focus() -> void:
	_start()
	var before: float = _lens._focus
	_fighter.global_position = Vector3(0.0, 0.0, 50.0)
	_lens._process(0.1)
	assert_almost_eq(_lens._focus, before, 0.001)


func test_the_focus_follows_a_cut_at_once_and_a_move_slowly() -> void:
	_start()
	_source.global_position += Vector3(0.0, 0.0, 0.5)
	_lens._process(0.01)
	assert_gt(_lens._find_focus(_fighters) - _lens._focus, 0.3)
	_source.global_position += Vector3(0.0, 0.0, 4.0)
	_lens._process(0.01)
	assert_almost_eq(_lens._focus, _lens._find_focus(_fighters), 0.001)


func test_it_gives_the_picture_back() -> void:
	_start()
	_lens.finish(false)
	assert_true(_source.current)
	assert_true(_lens.is_queued_for_deletion())


func test_the_dungeon_out_of_the_tree_comes_back_with_its_own_camera() -> void:
	var dungeon := Node3D.new()
	add_child_autofree(dungeon)
	_source.reparent(dungeon)
	_lens.reparent(dungeon)
	_start()
	_lens.finish(true)
	remove_child(dungeon)  # the loot screen takes its place
	EventBus.loot_screen_shown.emit()
	await get_tree().process_frame
	add_child(dungeon)
	assert_eq(get_viewport().get_camera_3d(), _source)


func test_after_a_victory_it_waits_for_the_loot_screen() -> void:
	_start()
	_lens.finish(true)
	assert_true(_lens.current)
	EventBus.loot_screen_shown.emit()
	assert_true(_source.current)
	assert_true(_lens.is_queued_for_deletion())
