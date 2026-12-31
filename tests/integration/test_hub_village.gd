extends GutTest
## The walkable village hub (docs/hub-and-missions.md, "3D hub"): layout,
## stations reachable from the square, ground and collision.

const HubScene = preload("res://scenes/hub/hub.tscn")
const _FollowCamera = preload("res://scenes/dungeon_world/follow_camera.gd")
const HubScript = preload("res://scenes/hub/hub.gd")
const _HouseBuilder = preload("res://scenes/hub/house_builder.gd")

var _hub: Node


func before_each() -> void:
	while TutorialManager.is_showing():  # left by the test of another scene
		TutorialManager._dismiss()
	get_tree().paused = false
	GameManager.new_game()
	SceneManager.clear_stack()
	_hub = HubScene.instantiate()
	get_tree().root.add_child(_hub)
	get_tree().current_scene = _hub
	await get_tree().process_frame


func after_each() -> void:
	if is_instance_valid(_hub):
		_hub.queue_free()
	SceneManager.clear_stack()
	get_tree().current_scene = null


## Point standing `dist` metres in front of a station (assets face +Z).
func _in_front(st: Dictionary, dist: float) -> Vector3:
	var front: Vector3 = Basis(Vector3.UP, float(st["yaw"])) * Vector3(0.0, 0.0, 1.0)
	return (st["pos"] as Vector3) + front * dist


func test_every_station_is_usable_from_its_front() -> void:
	for st in HubScript.STATIONS:
		var at: Vector3 = _in_front(st, 1.6)
		assert_eq(_hub.nearest_station(at), str(st["id"]),
			"standing in front of %s must offer it" % st["id"])


func test_station_fronts_face_the_square() -> void:
	# The front stays closer to the centre than the asset. The party camp is
	# a round campfire, usable from any side.
	for st in HubScript.STATIONS:
		if st["id"] == "party":
			continue
		var pos: Vector3 = st["pos"]
		var front: Vector3 = _in_front(st, 1.6)
		assert_lt(Vector2(front.x, front.z).length(), Vector2(pos.x, pos.z).length(),
			"%s must face the square" % st["id"])


func test_spawn_is_on_the_road_away_from_stations() -> void:
	assert_eq(_hub.nearest_station(HubScript.SPAWN), "")
	assert_eq(HubScript.ground_kind(HubScript.SPAWN.x, HubScript.SPAWN.z), "path_tile")


func test_ground_kinds() -> void:
	assert_eq(HubScript.ground_kind(0.0, 0.0), "cobble_tile")
	assert_eq(HubScript.ground_kind(-15.0, 1.0), "path_tile")
	assert_eq(HubScript.ground_kind(0.0, -20.0), "path_tile", "the north street")
	assert_eq(HubScript.ground_kind(15.0, 15.0), "", "under a house: its own floor")


func test_village_assets_are_all_loaded() -> void:
	var assets: Array = []
	for st in HubScript.STATIONS:
		assets.append(st["asset"])
		if st.has("keeper"):
			assets.append(st["keeper"])
	for it in _hub._get_scenery():
		assets.append(it["asset"])
	assets.append_array(_HouseBuilder.INTERIOR_PROPS)
	assets.append_array(["path_tile", "hk_wall", "hk_wall_window",
		"hk_wall_door", "hk_wall_up", "hk_wall_up_window", "hk_floor", "hk_roof_d6",
		"hk_gable_d6"])
	assets.append_array(StonePattern.files("cobble_tile"))
	for a in assets:
		assert_not_null(_hub._scene(str(a)), "asset %s must load" % a)


func test_party_lands_on_the_ground_and_stays_inside() -> void:
	for i in range(40):
		await get_tree().physics_frame
	var p: Node3D = _hub._player
	assert_almost_eq(p.global_position.y, 0.0, 0.3, "the leader stands on the ground")
	assert_lt(absf(p.global_position.x), HubScript.HALF_SIZE)


func test_unknown_station_does_nothing() -> void:
	_hub.use_station("nope")
	assert_false(SceneManager._is_transitioning, "no push may start")
	assert_false(SceneManager.can_go_back())
	assert_eq(get_tree().current_scene, _hub)


func test_station_frees_the_cursor_for_its_screen() -> void:
	# Input.mouse_mode always reads VISIBLE headless, so check the hub's own
	# cursor policy instead.
	assert_true(_hub.wants_captured_cursor(), "the live hub holds the cursor")
	_hub.use_station("departure")
	assert_false(_hub.wants_captured_cursor(), "the pushed screen is mouse-driven")
	await get_tree().process_frame
	assert_false(_hub.wants_captured_cursor(), "not during the fade either")
	assert_false(_hub._world_hud.is_prompting(), "no prompt during the fade")
	while SceneManager._is_transitioning:
		await get_tree().process_frame
	assert_ne(get_tree().current_scene, _hub, "the departure table replaced the hub")
	get_tree().current_scene.queue_free()


func test_party_camp_opens_the_game_menu() -> void:
	_hub.use_station("party")
	assert_true(_hub._game_menu.is_open())
	_hub._game_menu._close()


func test_game_menu_shortcut_releases_the_cursor() -> void:
	_hub._game_menu.open_tab(0)
	_hub._game_menu._open()
	assert_false(_hub.wants_captured_cursor(), "the open menu is mouse-driven")
	_hub._game_menu._close()
	assert_true(_hub.wants_captured_cursor(), "back to walking")


func test_esc_press_and_release_leaves_the_menu_open() -> void:
	var down := InputEventKey.new()
	down.keycode = KEY_ESCAPE
	down.pressed = true
	Input.parse_input_event(down)
	await get_tree().process_frame
	var up := InputEventKey.new()
	up.keycode = KEY_ESCAPE
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(_hub._game_menu.is_open(), "one Esc tap opens the menu and keeps it open")
	Input.parse_input_event(down)
	await get_tree().process_frame
	Input.parse_input_event(up)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(_hub._game_menu.is_open(), "a second tap closes it")


func test_e_at_a_station_opens_it() -> void:
	var st: Dictionary = HubScript.STATIONS[0]
	_hub._near_station = str(st["id"])
	var ev := InputEventKey.new()
	ev.keycode = KEY_E
	ev.pressed = true
	_hub._unhandled_input(ev)
	assert_true(SceneManager._is_transitioning, "E starts the push")
	while SceneManager._is_transitioning:
		await get_tree().process_frame
	assert_ne(get_tree().current_scene, _hub)
	get_tree().current_scene.queue_free()


func test_the_station_opens_with_the_chosen_key() -> void:
	var bindings: Array = InputMap.action_get_events("interact")
	var chosen := InputEventKey.new()
	chosen.keycode = KEY_P
	InputMap.action_erase_events("interact")
	InputMap.action_add_event("interact", chosen)
	_hub._near_station = "departure"
	var old := InputEventKey.new()
	old.keycode = KEY_E
	old.pressed = true
	_hub._unhandled_input(old)
	assert_false(SceneManager.is_transitioning(), "E does nothing any more")
	var pressed: InputEventKey = chosen.duplicate()
	pressed.pressed = true
	_hub._unhandled_input(pressed)
	assert_true(SceneManager.is_transitioning())
	InputMap.action_erase_events("interact")
	for event in bindings:
		InputMap.action_add_event("interact", event)
	while SceneManager.is_transitioning():
		await get_tree().process_frame
	get_tree().current_scene.queue_free()


func test_the_prompt_is_written_again_after_the_menu() -> void:
	_hub._prompt_station = "departure"
	_hub._game_menu.closed.emit()
	assert_eq(_hub._prompt_station, "", "the key may have changed in the options")


func test_the_prompt_follows_the_station() -> void:
	for id in ["departure", "doctor"]:
		_hub._show_prompt(id)
		assert_string_ends_with(_hub._world_hud.get_prompt(), _hub.station_label(id))
	_hub._show_prompt("")
	assert_false(_hub._world_hud.is_prompting())


func test_doctor_heals_the_squad_in_place() -> void:
	var party = GameManager.party
	var tree: PassiveTreeData = PassiveTreeDatabase.get_passive_tree()
	var id: String = party.squad[0]
	party.set_current_hp(id, 1, tree)
	_hub.use_station("doctor")
	assert_eq(party.get_current_hp(id), party.get_max_hp(id, tree))
	assert_false(SceneManager._is_transitioning, "the doctor opens no screen")


func test_houses_close_the_square() -> void:
	var specs: Array[Dictionary] = HubScript.house_specs()
	assert_eq(specs.size(), 32, "20 round the square, 3 per street")
	# every point of the square's edge outside the street mouths is a facade
	var edge: float = HubScript.PLAZA_HALF + 0.5
	for t in [-11.0, -7.0, -3.0, 3.0, 7.0, 11.0]:
		for p in [Vector3(t, 0, -edge), Vector3(t, 0, edge), Vector3(-edge, 0, t), Vector3(edge, 0, t)]:
			var covered := false
			for h in _hub._houses:
				if _HouseBuilder.inside(h, p):
					covered = true
			assert_true(covered, "a house stands behind the square's edge at %s" % p)


func test_stalls_have_their_keeper_behind_them() -> void:
	for st in HubScript.STATIONS:
		if not st.has("keeper"):
			continue
		var k: Vector3 = HubScript.keeper_position(st)
		var front: Vector3 = _in_front(st, 1.6)
		assert_gt(k.distance_to(front), 2.5, "%s's keeper stands behind the stall" % st["id"])
		for h in _hub._houses:
			assert_false(_HouseBuilder.inside(h, k), "%s's keeper is not inside a house" % st["id"])


func test_keepers_are_alive_and_greet_the_leader() -> void:
	for st in _hub.STATIONS:
		if not st.has("keeper"):
			continue
		var face: FaceMotion = FaceMotion.of(_hub._keepers[st["keeper"]])
		assert_not_null(face, "%s has a living face" % st["keeper"])
		_hub._greet(st["keeper"])
		assert_gt(face._speech_left, 0.0, "%s speaks" % st["keeper"])
	_hub._greet("")
	assert_ne(LoosePieces.wind, Vector3.ZERO, "a breeze in the streets")
	get_tree().root.remove_child(_hub)
	assert_eq(LoosePieces.wind, Vector3.ZERO, "that stays there")
	get_tree().root.add_child(_hub)


func test_entering_a_house_keeps_its_roof_and_brings_the_camera_in() -> void:
	var house: Dictionary = {}
	for h in _hub._houses:
		if h["door"]:
			house = h
			break
	var root: Node3D = house["root"]
	await get_tree().physics_frame
	_hub._player.global_position = root.global_position + Vector3(0.0, 0.1, 0.0)
	_hub._player.look_pitch = -1.0  # camera ray goes up: only the ceiling stops it
	_hub._process(0.0)
	assert_true(_hub._in_house)
	assert_true((house["upper"] as Node3D).visible, "inside: the roof and upper storey stay")
	var pivot: Vector3 = _hub._player.global_position + Vector3(0.0, _FollowCamera.PIVOT_HEIGHT, 0.0)
	var cam: Vector3 = _hub._camera.global_position
	assert_lt(cam.distance_to(pivot), HubScript.INDOOR_CAMERA_DISTANCE + 0.01, "the camera comes closer")
	assert_lt(cam.y, _HouseBuilder.STOREY - _HouseBuilder.FLOOR_TOP - _HouseBuilder.CEILING_T,
		"the camera stays under the ceiling")
	assert_true(_HouseBuilder.inside(house, cam), "the camera stays in the room")
	# Facing the back wall a step inside the doorway, the camera ray runs out
	# through the door: only INDOOR_CAMERA_DISTANCE holds the camera in.
	var stand: Vector3 = root.global_transform * ((house["door_local"] as Vector3) + Vector3(0.0, 0.1, -1.0))
	_hub._player.global_position = stand
	_hub._player.rotation.y = root.global_rotation.y
	_hub._player.look_pitch = 0.0
	_hub._follow_cam.sync(_hub._camera, _hub._player)
	pivot = stand + Vector3(0.0, _FollowCamera.PIVOT_HEIGHT, 0.0)
	assert_gt(_hub._camera.global_position.distance_to(pivot), HubScript.INDOOR_CAMERA_DISTANCE + 1.0,
		"the ray is clear past the indoor distance")
	_hub._process(0.0)
	assert_true(_hub._in_house)
	assert_almost_eq(_hub._camera.global_position.distance_to(pivot), HubScript.INDOOR_CAMERA_DISTANCE, 0.01,
		"inside, the hub caps the camera")
	_hub._player.look_pitch = 0.0
	_hub._player.global_position = HubScript.SPAWN
	_hub._process(0.0)
	assert_false(_hub._in_house)
	assert_true((house["upper"] as Node3D).visible, "outside: the house is whole")


## A capsule of the leader's radius (dungeon_player CAP_R 0.3) at `at`,
## from 0.15 m up: it clears the floor step, see test_floor_step_is_climbable.
func _capsule_hits(at: Vector3) -> int:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.6
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(), at + Vector3(0.0, 0.95, 0.0))
	q.collision_mask = 1
	q.exclude = [_hub._player.get_rid()]
	return _hub.get_world_3d().direct_space_state.intersect_shape(q, 8).size()


func test_every_door_can_be_walked_through() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var doors: int = 0
	for h in _hub._houses:
		var door: Vector3 = _HouseBuilder.door_position(h)
		if door == Vector3.INF:
			continue
		doors += 1
		var out: Vector3 = (h["root"] as Node3D).global_transform.basis.z
		var front: Vector3 = door + out * 0.7
		var inside: Vector3 = door - out * 0.8
		assert_lt(maxf(absf(front.x), absf(front.z)), HubScript.PLAZA_HALF,
			"door %s opens on the square" % door)
		assert_eq(_capsule_hits(front), 0, "nothing blocks the way to the door at %s" % door)
		assert_eq(_capsule_hits(door), 0, "the doorway at %s is open" % door)
		assert_eq(_capsule_hits(inside), 0, "the room behind the door at %s is free" % door)
	assert_eq(doors, 16, "every ring house opening on the square has a door")


func test_floor_step_is_climbable() -> void:
	# A 0.3 m capsule climbs a step while the contact on its rounded bottom is
	# under the 45 degree floor angle: height < r * (1 - cos 45).
	var limit: float = 0.3 * (1.0 - cos(deg_to_rad(45.0)))
	assert_lt(_HouseBuilder.FLOOR_TOP, limit, "the doorway step stays climbable")


func test_streets_are_closed_at_the_blockers() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var b: float = HubScript.BLOCK_AT
	for p in [Vector3(0, 0, b), Vector3(0, 0, -b), Vector3(b, 0, 0), Vector3(-b, 0, 0)]:
		assert_gt(_capsule_hits(p), 0, "a wall closes the street at %s" % p)


func test_no_station_through_a_wall() -> void:
	# inside the east house at z = 9, a step from the weaver's stall
	var pos := Vector3(12.55, 0.1, 6.55)
	assert_eq(_hub.nearest_station(pos), "weaver", "without the rule this spot offers the weaver")
	_hub._player.global_position = pos
	_hub._update_houses()
	assert_true(_hub._in_house)
	_hub._near_station = "stale"
	_hub._process(0.0)
	assert_eq(_hub._near_station, "", "no prompt from inside a house")


func test_back_from_a_mission_the_village_tells_the_pay() -> void:
	_hub.receive_data({})
	assert_false(_hub._world_hud._toast.visible, "nothing to tell after another screen")
	_hub.receive_data({"mission_done": "mission_easy_01", "gold": 20})
	assert_true(_hub._world_hud._toast.visible)
	assert_eq(_hub._world_hud._toast.text, "Wolves at the Edge: done, 20 gold earned")
	_hub.receive_data({"mission_done": "mission_easy_01", "gold": 20,
		"items": [ItemDatabase.get_item("spatial_rune")]})
	assert_eq(_hub._world_hud._toast.text,
		"Wolves at the Edge: done, 20 gold and Spatial Rune earned")
