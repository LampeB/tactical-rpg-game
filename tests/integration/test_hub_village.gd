extends GutTest
## The walkable village hub (docs/hub-and-missions.md, "3D hub"): layout,
## stations reachable from the square, ground and collision.

const HubScene = preload("res://scenes/hub/hub.tscn")
const HubScript = preload("res://scenes/hub/hub.gd")

var _hub: Node


func before_each() -> void:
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
	assert_eq(HubScript.ground_kind(15.0, 15.0), "grass_tile")


func test_village_assets_are_all_loaded() -> void:
	var assets: Array = []
	for st in HubScript.STATIONS:
		assets.append(st["asset"])
	for it in HubScript.SCENERY:
		assets.append(it["asset"])
	assets.append_array(["fence", "grass_tile", "path_tile", "cobble_tile"])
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
	_hub.use_station("mission_board")
	assert_false(_hub.wants_captured_cursor(), "the pushed screen is mouse-driven")
	await get_tree().process_frame
	assert_false(_hub.wants_captured_cursor(), "not during the fade either")
	assert_false(_hub._prompt.visible, "no prompt during the fade")
	while SceneManager._is_transitioning:
		await get_tree().process_frame
	assert_ne(get_tree().current_scene, _hub, "the mission board replaced the hub")
	get_tree().current_scene.queue_free()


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


func test_doctor_heals_the_squad_in_place() -> void:
	var party = GameManager.party
	var tree: PassiveTreeData = PassiveTreeDatabase.get_passive_tree()
	var id: String = party.squad[0]
	party.set_current_hp(id, 1, tree)
	_hub.use_station("doctor")
	assert_eq(party.get_current_hp(id), party.get_max_hp(id, tree))
	assert_false(SceneManager._is_transitioning, "the doctor opens no screen")
