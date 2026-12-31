extends GutTest
## Third-person follow camera in the dungeon world
## (docs/dungeon-world-system.md, "Third-person navigation").

const DungeonWorldScene = preload("res://scenes/dungeon_world/dungeon_world.tscn")
const _FollowCamera = preload("res://scenes/dungeon_world/follow_camera.gd")
const _MissionLauncher = preload("res://scripts/utils/mission_launcher.gd")
const RoomInstance = preload("res://scenes/dungeon_world/room_instance.gd")

var _dw: Node3D = null


func before_each() -> void:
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
	return _dw._player.global_position + Vector3(0.0, _FollowCamera.PIVOT_HEIGHT, 0.0)


func test_cursor_is_held_only_while_walking() -> void:
	# Input.mouse_mode always reads VISIBLE headless: check the policy.
	assert_eq(_dw.get_wanted_cursor(), Input.MOUSE_MODE_CAPTURED)
	_dw._open_exit_panel()
	assert_eq(_dw.get_wanted_cursor(), Input.MOUSE_MODE_VISIBLE, "its choices are clicked")
	_dw._room_panel.closed.emit("exit_stay", null)
	assert_eq(_dw.get_wanted_cursor(), Input.MOUSE_MODE_CAPTURED)
	SceneManager._is_transitioning = true
	assert_eq(_dw.get_wanted_cursor(), Input.MOUSE_MODE_VISIBLE, "free for the next screen")
	SceneManager._is_transitioning = false


func test_offset_is_behind_and_above_when_looking_down() -> void:
	var flat: Vector3 = _FollowCamera.offset(0.0, 0.0, 5.0)
	assert_almost_eq(flat, Vector3(0.0, 0.0, 5.0), Vector3.ONE * 0.001, "behind = +Z at yaw 0")
	var down: Vector3 = _FollowCamera.offset(0.0, -0.35, 5.0)
	assert_gt(down.y, 0.0, "looking down raises the camera")
	assert_almost_eq(down.length(), 5.0, 0.001)
	var turned: Vector3 = _FollowCamera.offset(PI / 2.0, 0.0, 5.0)
	assert_almost_eq(turned.x, 5.0, 0.001, "the camera turns with the view")


func test_max_distance_brings_the_camera_closer_in_open_space() -> void:
	_dw._follow_cam.sync(_dw._camera, _dw._player, 2.5)
	assert_almost_eq(_dw._camera.global_position.distance_to(_pivot()), 2.5, 0.01)
	_dw._follow_cam.sync(_dw._camera, _dw._player, 9.0)
	assert_almost_eq(_dw._camera.global_position.distance_to(_pivot()), _FollowCamera.DISTANCE, 0.01,
		"never further than DISTANCE")


func test_camera_follows_behind_the_leader_in_open_space() -> void:
	_dw._sync_follow_camera()
	var cam: Camera3D = _dw._camera
	assert_almost_eq(cam.global_position.distance_to(_pivot()), _FollowCamera.DISTANCE, 0.01)
	# Looking where the party faces: the camera's forward matches the body's.
	var cam_fwd: Vector3 = -cam.global_transform.basis.z
	var body_fwd: Vector3 = -_dw._player.global_transform.basis.z
	assert_gt(Vector2(cam_fwd.x, cam_fwd.z).normalized().dot(Vector2(body_fwd.x, body_fwd.z)), 0.99)


## Takes away the furniture that may stand where a test drops the party: only the wall is tested.
func _clear_furniture() -> void:
	for body in _dw.find_children("Dressing", "StaticBody3D", true, false):
		body.free()


## Room-side face of the wall collision along +Z / +X from the room centre.
func _wall_face() -> float:
	return RoomInstance.ROOM_SIZE / 2.0 - RoomInstance.WALL_COLLISION_DEPTH


func test_wall_pulls_the_camera_in_and_hides_the_leader() -> void:
	var centre: Vector3 = _dw._room_world_pos(_dw._current_room_id)
	_dw._player.rotation.y = 0.0
	_dw._player.look_pitch = -0.2
	# Back near the room's +Z wall, off the door column (x = 0): the camera
	# behind would be outside.
	_clear_furniture()
	_dw._player.global_position = centre + Vector3(-5.0, 0.1, _wall_face() - 0.8)
	await get_tree().physics_frame
	_dw._sync_follow_camera()
	var dist: float = _dw._camera.global_position.distance_to(_pivot())
	assert_lt(dist, _FollowCamera.DISTANCE - 1.0, "pulled in front of the wall")
	assert_lt(_dw._camera.global_position.z, centre.z + _wall_face(), "room side of the wall")
	assert_false(_dw._player._visual_model.visible, "camera inside the leader: hidden")


func test_camera_stays_out_of_the_wall_with_the_party_flat_against_it() -> void:
	var centre: Vector3 = _dw._room_world_pos(_dw._current_room_id)
	var cap_r: float = _dw._player.CAP_R
	_clear_furniture()
	for pitch in [0.2, -0.35, -1.2]:
		_dw._player.rotation.y = 0.0
		_dw._player.look_pitch = pitch
		_dw._player.global_position = centre + Vector3(-5.0, 0.1, _wall_face() - cap_r)
		await get_tree().physics_frame
		_dw._sync_follow_camera()
		var cam: Vector3 = _dw._camera.global_position
		assert_true(cam.z < centre.z + _wall_face() or cam.y > RoomInstance.WALL_HEIGHT,
			"pitch %.2f: camera at %s is not inside the wall" % [pitch, cam])


func test_furniture_behind_the_leader_pulls_the_camera_in() -> void:
	_clear_furniture()
	var p: CharacterBody3D = _dw._player
	p.rotation.y = 0.0
	p.look_pitch = 0.0
	var shelf := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = RoomDressing.SIZES["bookshelf"]
	var col := CollisionShape3D.new()
	col.shape = shape
	shelf.add_child(col)
	_dw.add_child(shelf)
	shelf.global_position = p.global_position + Vector3(0.0, shape.size.y / 2.0, 2.0)
	await get_tree().physics_frame
	_dw._sync_follow_camera()
	assert_lt(_dw._camera.global_position.z, shelf.global_position.z - shape.size.z / 2.0, "in front of the shelf")


func test_followers_do_not_step_into_a_side_wall() -> void:
	var centre: Vector3 = _dw._room_world_pos(_dw._current_room_id)
	var p: CharacterBody3D = _dw._player
	_clear_furniture()
	p.rotation.y = 0.0  # basis.x = +X: follower 1 steps toward the +X wall
	# Away from the door gap in the middle of the wall (DOOR_WIDTH 4 m).
	var pos: Vector3 = centre + Vector3(_wall_face() - p.CAP_R, 0.1, -5.0)
	p.global_position = pos
	await get_tree().physics_frame
	p.teleport_party(pos, Vector3(0, 0, -1))
	var follower: Node3D = p._follower_nodes[0]
	assert_lt(follower.global_position.x, centre.x + _wall_face(), "follower stays in the room")


func test_party_models_are_shown_and_spread() -> void:
	var p: CharacterBody3D = _dw._player
	_dw._sync_follow_camera()
	assert_true(p._visual_model.visible, "third person shows the leader")
	var positions: Array[Vector3] = p.get_party_world_positions()
	assert_eq(positions.size(), 3, "new game: a squad of three")
	for i in range(1, positions.size()):
		assert_true(p._follower_nodes[i - 1].visible)
		assert_gt(Vector2(positions[i].x - positions[0].x, positions[i].z - positions[0].z).length(), 0.5,
			"follower %d is not stacked on the leader" % i)
	assert_gt(positions[1].distance_to(positions[2]), 0.5, "followers on both sides")


func test_steep_pitch_in_open_space_hides_no_one() -> void:
	# Looking straight down from high above the party: everyone stays shown.
	var p: CharacterBody3D = _dw._player
	p.look_pitch = p.PITCH_MIN
	p.teleport_party(p.global_position, -p.global_transform.basis.z)
	_dw._sync_follow_camera()
	assert_true(p._visual_model.visible)
	for i in range(p._follower_nodes.size()):
		assert_true(p._follower_nodes[i].visible, "follower %d shown" % (i + 1))
