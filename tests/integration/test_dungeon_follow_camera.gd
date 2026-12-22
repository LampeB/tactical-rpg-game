extends GutTest
## Third-person follow camera in the dungeon world
## (docs/dungeon-world-system.md, "Third-person navigation").

const DungeonWorldScene = preload("res://scenes/dungeon_world/dungeon_world.tscn")
const _DungeonWorld = preload("res://scenes/dungeon_world/dungeon_world.gd")
const _MissionLauncher = preload("res://scripts/utils/mission_launcher.gd")

var _dw: Node3D = null


func before_each() -> void:
	if GameManager.party == null or GameManager.party.squad.is_empty():
		GameManager.new_game()
	var mission: MissionData = MissionDatabase.get_mission("mission_easy_01")
	DungeonManager.register_generated_dungeon(_MissionLauncher.build_dungeon(mission, "cam_run", 21))
	_dw = DungeonWorldScene.instantiate()
	add_child_autofree(_dw)
	await get_tree().process_frame
	_dw.receive_data(_MissionLauncher.build_dungeon_scene_data(mission, "cam_run"))
	await get_tree().physics_frame
	await get_tree().physics_frame


func after_each() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _pivot() -> Vector3:
	return _dw._player.global_position + Vector3(0.0, _DungeonWorld.CAM_PIVOT_HEIGHT, 0.0)


func test_offset_is_behind_and_above_when_looking_down() -> void:
	var flat: Vector3 = _DungeonWorld.follow_camera_offset(0.0, 0.0, 5.0)
	assert_almost_eq(flat, Vector3(0.0, 0.0, 5.0), Vector3.ONE * 0.001, "behind = +Z at yaw 0")
	var down: Vector3 = _DungeonWorld.follow_camera_offset(0.0, -0.35, 5.0)
	assert_gt(down.y, 0.0, "looking down raises the camera")
	assert_almost_eq(down.length(), 5.0, 0.001)
	var turned: Vector3 = _DungeonWorld.follow_camera_offset(PI / 2.0, 0.0, 5.0)
	assert_almost_eq(turned.x, 5.0, 0.001, "the camera turns with the view")


func test_camera_follows_behind_the_leader_in_open_space() -> void:
	_dw._sync_follow_camera()
	var cam: Camera3D = _dw._camera
	assert_almost_eq(cam.global_position.distance_to(_pivot()), _DungeonWorld.CAM_DISTANCE, 0.01)
	# Looking where the party faces: the camera's forward matches the body's.
	var cam_fwd: Vector3 = -cam.global_transform.basis.z
	var body_fwd: Vector3 = -_dw._player.global_transform.basis.z
	assert_gt(Vector2(cam_fwd.x, cam_fwd.z).normalized().dot(Vector2(body_fwd.x, body_fwd.z)), 0.99)


func test_wall_pulls_the_camera_in_and_hides_the_leader() -> void:
	var room_id: String = _dw._current_room_id
	_dw._player.rotation.y = 0.0
	_dw._player.look_pitch = -0.2
	# Back to the room's +Z wall: the camera behind would be outside.
	_dw._player.global_position = _dw._room_world_pos(room_id) + Vector3(0.0, 0.1, 10.5)
	await get_tree().physics_frame
	_dw._sync_follow_camera()
	var dist: float = _dw._camera.global_position.distance_to(_pivot())
	assert_lt(dist, _DungeonWorld.CAM_DISTANCE - 1.0, "pulled in front of the wall")
	assert_gte(dist, _DungeonWorld.CAM_MIN_DISTANCE - 0.01)
	assert_false(_dw._player._visual_model.visible, "camera inside the leader: hidden")


func test_party_models_are_shown_and_spread() -> void:
	var p: CharacterBody3D = _dw._player
	_dw._sync_follow_camera()
	assert_true(p._visual_model.visible, "third person shows the leader")
	var positions: Array[Vector3] = p.get_party_world_positions()
	for i in range(1, positions.size()):
		assert_true(p._follower_nodes[i - 1].visible)
		assert_gt(Vector2(positions[i].x - positions[0].x, positions[i].z - positions[0].z).length(), 0.5,
			"follower %d is not stacked on the leader" % i)
	if positions.size() == 3:
		assert_gt(positions[1].distance_to(positions[2]), 0.5, "followers on both sides")
