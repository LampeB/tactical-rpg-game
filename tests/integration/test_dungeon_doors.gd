extends GutTest
## Doors between rooms and the way out offered at the end of a dungeon
## (docs/dungeon-world-system.md, "Doors" and "Way out").

const DungeonWorldScene = preload("res://scenes/dungeon_world/dungeon_world.tscn")
const DungeonDoor = preload("res://scenes/dungeon_world/dungeon_door.gd")
const RoomInstance = preload("res://scenes/dungeon_world/room_instance.gd")
const _MissionLauncher = preload("res://scripts/utils/mission_launcher.gd")

var _dw: Node3D = null
var _mission: MissionData = null


func before_each() -> void:
	GameManager.new_game()
	_mission = MissionDatabase.get_mission("mission_easy_01")
	DungeonManager.register_generated_dungeon(_MissionLauncher.build_dungeon(_mission, "door_run", 21))
	_dw = await _open_dungeon()


func after_each() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _open_dungeon() -> Node3D:
	var dw: Node3D = DungeonWorldScene.instantiate()
	add_child_autofree(dw)
	await get_tree().process_frame
	dw.receive_data(_MissionLauncher.build_dungeon_scene_data(_mission, "door_run"))
	await get_tree().physics_frame
	return dw


## The first door of the entrance, with the party standing in front of it.
func _stand_at_first_door() -> Node3D:
	var door: Node3D = _dw._room_doors[_dw._current_room_id][0]["door"]
	var inward: Vector3 = (_dw._room_world_pos(_dw._current_room_id) - door.global_position).normalized()
	_dw._place_party(door.global_position + inward * 2.0 + Vector3(0.0, 0.1, 0.0))
	_dw._check_interact_prompt()
	return door


## Every room entered, every fight won, standing in a room with no prop.
func _finish_dungeon() -> void:
	for rd in _dw._dungeon_data.rooms:
		_dw._cleared_rooms[rd.id] = true
		_dw._minimap.reveal_room(rd.id)


func test_one_door_per_connection_shut_at_the_start() -> void:
	var pairs: Dictionary = {}
	for rd in _dw._dungeon_data.rooms:
		for side in rd.connections:
			pairs[DungeonDoor.key_of(rd.id, rd.connections[side])] = true
	assert_eq(_dw._doors.size(), pairs.size())
	for key in _dw._doors:
		var door: Node3D = _dw._doors[key]
		assert_false(door.is_open())
		assert_eq(door.visible, door.room_ids.has(_dw._current_room_id), "only the doors of the first room show")


func test_a_door_stands_in_the_gap_of_both_its_rooms() -> void:
	for key in _dw._doors:
		var door: Node3D = _dw._doors[key]
		for id in door.room_ids:
			var room: Node3D = _dw._room_nodes[id]
			var nearest: float = INF
			for side in ["N", "S", "E", "W"]:
				for offset in range(2):  # no room is wider than two cells
					var gap: Vector3 = room.position + room.door_gap_geometry(side, offset)["pos"]
					nearest = minf(nearest, Vector2(gap.x - door.position.x, gap.z - door.position.z).length())
			assert_lt(nearest, 0.5, "%s in %s" % [key, id])


func test_a_shut_door_blocks_the_way() -> void:
	var door: Node3D = _stand_at_first_door()
	await get_tree().physics_frame
	var out: Vector3 = door.global_position - _dw._player.global_position
	out.y = 0.0
	assert_true(_dw._player.test_move(_dw._player.global_transform, out * 2.0))
	door.open(1, false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_false(_dw._player.test_move(_dw._player.global_transform, out * 2.0), "an open door lets the party through")


func test_opening_a_door_shows_the_next_room_but_does_not_enter_it() -> void:
	var door: Node3D = _stand_at_first_door()
	assert_string_ends_with(_dw._world_hud.get_prompt(), "Open the door")
	var next: String = door.get_other_room(_dw._current_room_id)
	assert_false(_dw._room_nodes[next].visible)
	_dw._try_interact()
	assert_true(door.is_open())
	assert_true(_dw._room_nodes[next].visible)
	assert_does_not_have(_dw._minimap.get_revealed_ids(), next, "the map waits until the party goes in")
	_dw._check_interact_prompt()
	assert_false(_dw._prompt_visible, "nothing to ask of an open door")


func test_leaves_swing_away_from_the_party() -> void:
	var door: Node3D = _stand_at_first_door()
	door.open_from(_dw._player.global_position)
	var side: float = signf(door.to_local(_dw._player.global_position).z)
	door.open(door.get_swing(), false)
	for hinge in door._hinges:
		var tip: Vector3 = hinge.transform * (hinge.get_child(0) as Node3D).position
		assert_eq(signf(tip.z), -side)


func test_a_sealed_door_stays_shut() -> void:
	var door: Node3D = _stand_at_first_door()
	_dw._secret_locked[door.get_other_room(_dw._current_room_id)] = true
	_dw._refresh_prompt()
	assert_string_ends_with(_dw._world_hud.get_prompt(), "Sealed door")
	_dw._try_interact()
	assert_false(door.is_open())


func test_open_doors_are_saved_with_the_run() -> void:
	var door: Node3D = _stand_at_first_door()
	_dw._try_interact()
	_dw._exit_offered = true
	# Through JSON, as the save file does.
	var run: Dictionary = JSON.parse_string(JSON.stringify(_dw.snapshot_run()))
	var again: Node3D = await _open_dungeon()
	again.apply_run_state(run)
	var key: String = DungeonDoor.key_of(door.room_ids[0], door.room_ids[1])
	for other in again._doors:
		assert_eq(again._doors[other].is_open(), other == key)
	assert_eq(again._doors[key].get_swing(), door.get_swing())
	assert_true(again._room_nodes[door.room_ids[0]].visible and again._room_nodes[door.room_ids[1]].visible)
	assert_true(again._exit_offered)


func test_a_run_saved_before_doors_opens_those_already_crossed() -> void:
	var door: Node3D = _dw._room_doors[_dw._current_room_id][0]["door"]
	_dw._minimap.reveal_room(door.get_other_room(_dw._current_room_id))
	var run: Dictionary = _dw.snapshot_run()
	run.erase("open_doors")
	var again: Node3D = await _open_dungeon()
	again.apply_run_state(run)
	var crossed: String = DungeonDoor.key_of(door.room_ids[0], door.room_ids[1])
	for key in again._doors:
		assert_eq(again._doors[key].is_open(), key == crossed)


func test_a_run_saved_in_the_wider_rooms_resumes_in_the_middle_of_its_room() -> void:
	var centre: Vector3 = _dw._room_world_pos(_dw._current_room_id)
	_dw._player.position = centre + Vector3(-7.8, 0.1, 0.0)  # inside today's wall
	var run: Dictionary = _dw.snapshot_run()
	run.erase("open_doors")
	var again: Node3D = await _open_dungeon()
	again.apply_run_state(run)
	assert_almost_eq(again._player.position.x, centre.x, 0.01)
	assert_almost_eq(again._player.position.z, centre.z, 0.01)


func test_the_party_lines_up_in_front_of_a_wall() -> void:
	var centre: Vector3 = _dw._room_world_pos(_dw._current_room_id)
	var spot: Vector3 = centre + Vector3(-5.5, 0.1, 3.4)
	_dw._player.global_position = spot
	await get_tree().physics_frame
	_dw._player.teleport_party(spot, Vector3(1, 0, 0))
	var wall: float = centre.x - RoomInstance.ROOM_SIZE / 2.0 + RoomInstance.WALL_COLLISION_DEPTH
	for place in _dw._player.get_party_world_positions():
		assert_gt(place.x, wall)
	assert_gt(_dw._player._history_positions[0].x, wall, "nor does the trail they follow")


func test_a_resumed_party_stays_in_front_of_the_wall_behind_it() -> void:
	var centre: Vector3 = _dw._room_world_pos(_dw._current_room_id)
	_dw._player.global_position = centre + Vector3(-6.6, 0.1, 3.4)
	_dw._player.rotation.y = -PI / 2.0  # its back to the wall
	var run: Dictionary = _dw.snapshot_run()
	_dw.queue_free()  # its walls stand at the same place
	await get_tree().physics_frame
	await get_tree().physics_frame
	var again: Node3D = DungeonWorldScene.instantiate()
	add_child_autofree(again)
	var data: Dictionary = _MissionLauncher.build_dungeon_scene_data(_mission, "door_run")
	data["resume_run"] = run
	again.receive_data(data)  # the walls are built in this very frame
	for i in range(4):
		await get_tree().physics_frame
	var wall: float = centre.x - RoomInstance.ROOM_SIZE / 2.0 + RoomInstance.WALL_COLLISION_DEPTH
	for place in again._player.get_party_world_positions():
		assert_gt(place.x, wall)


func test_a_click_goes_through_hidden_walls_and_doors() -> void:
	for body in _dw.find_children("*", "StaticBody3D", true, false):
		assert_false(body.input_ray_pickable, str(body.get_path()))


func test_a_fight_hides_the_door_with_its_wall() -> void:
	var entry: Dictionary = _dw._room_doors[_dw._current_room_id][0]
	var door: Node3D = entry["door"]
	_dw._begin_combat_view(_dw._current_room_id)
	_dw._update_combat_cutaway(door.global_position + Vector3(0.0, 4.0, 0.0))
	assert_false(door.visible)
	_dw._update_combat_cutaway(_dw._room_world_pos(_dw._current_room_id) + Vector3(0.0, 4.0, 0.0))
	assert_true(door.visible)
	_dw._end_combat_view()


func test_a_fight_draws_only_its_room() -> void:
	var door: Node3D = _stand_at_first_door()
	_dw._try_interact()
	var next: String = door.get_other_room(_dw._current_room_id)
	_dw._begin_combat_view(_dw._current_room_id)
	assert_false(_dw._room_nodes[next].visible)
	assert_eq(door._hinges[0].rotation.y, 0.0, "the open door looks shut")
	_dw._end_combat_view()
	assert_true(_dw._room_nodes[next].visible)
	assert_true(door.visible)
	assert_ne(door._hinges[0].rotation.y, 0.0)


## Goes into the first fight of the dungeon as the game does.
func _start_fight() -> void:
	for rd in _dw._dungeon_data.rooms:
		if rd.room_type == Enums.RoomType.COMBAT:
			_dw._current_room_id = rd.id
			_dw._reveal_room(rd.id)
			_dw._start_dungeon_combat(rd)
			return


func test_a_fled_fight_gives_the_walls_and_the_doors_back() -> void:
	_start_fight()
	var room: Node3D = _dw._room_nodes[_dw._current_room_id]
	var door: Node3D = _dw._room_doors[_dw._current_room_id][0]["door"]
	assert_false(_dw._shown_before_combat.is_empty(), "the fight draws its room only")
	_dw._combat_bridge.view_moved.emit(_dw._room_world_pos(_dw._current_room_id) + Vector3(0.0, 4.0, 0.0))
	assert_true(door.visible, "seen from inside the room")
	_dw._combat_bridge.view_moved.emit(door.global_position + Vector3(0.0, 4.0, 0.0))
	assert_false(door.visible, "cut away when the view goes past it")
	_dw._combat_bridge._on_combat_finished({"victory": false, "player_fled": true})
	await wait_process_frames(2)
	assert_true(room.visible and door.visible)
	assert_true(_dw._shown_before_combat.is_empty())


func test_the_walls_come_back_behind_the_loot_screen() -> void:
	var door: Node3D = _stand_at_first_door()
	_dw._try_interact()
	var next: Node3D = _dw._room_nodes[door.get_other_room(_dw._current_room_id)]
	_dw._begin_combat_view(_dw._current_room_id)
	_dw._wait_for_loot_screen({})
	assert_false(next.visible)
	EventBus.loot_screen_shown.emit()
	assert_true(next.visible)


func test_the_way_out_opens_on_its_own() -> void:
	_finish_dungeon()
	_dw._process(0.0)
	assert_not_null(_dw._room_panel)


func test_the_panel_of_the_exit_counts_as_the_offer() -> void:
	_dw._open_exit_panel()
	assert_false(_dw._exit_offered, "there is still something to do")
	_dw._room_panel.closed.emit("leave", null)
	_finish_dungeon()
	_dw._open_exit_panel()
	assert_true(_dw._exit_offered)


func test_the_way_out_is_offered_once() -> void:
	_dw._check_exit_offer()
	assert_null(_dw._room_panel, "a dungeon just entered is not explored")
	_finish_dungeon()
	_dw._check_exit_offer()
	assert_not_null(_dw._room_panel)
	assert_eq(_dw._room_panel._list.answers[0].action, "exit_leave")
	_dw._room_panel.closed.emit("leave", null)
	_dw._check_exit_offer()
	assert_null(_dw._room_panel, "staying is not asked again")


func test_the_way_out_waits_for_the_last_fight_and_the_last_prop() -> void:
	_finish_dungeon()
	for rd in _dw._dungeon_data.rooms:
		if rd.room_type == Enums.RoomType.BOSS:
			_dw._cleared_rooms.erase(rd.id)
	_dw._check_exit_offer()
	assert_null(_dw._room_panel, "the boss still lives")
	_finish_dungeon()
	_dw._room_nodes[_dw._current_room_id]._register_interactable(Vector3.ZERO)
	_dw._check_exit_offer()
	assert_null(_dw._room_panel, "the prop of the last room is not used yet")
	_dw._minimap.set_room_used(_dw._current_room_id)
	_dw._check_exit_offer()
	assert_not_null(_dw._room_panel)


func test_a_hidden_room_does_not_hold_back_the_offer() -> void:
	var seen := RoomData.new()
	seen.id = "seen"
	var hidden := RoomData.new()
	hidden.id = "hidden"
	hidden.is_secret = true
	assert_true(_dw.is_fully_explored([seen, hidden], ["seen"]))
	hidden.is_secret = false
	assert_false(_dw.is_fully_explored([seen, hidden], ["seen"]))
