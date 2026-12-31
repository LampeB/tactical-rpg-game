extends GutTest
## Towns: teleporting from the departure table, the town kept by a save and a
## dungeon, and the layout of Tarvil (docs/hub-and-missions.md, "Towns").

const HubScene := preload("res://scenes/hub/hub.tscn")
const TarvilScene := preload("res://scenes/hub/tarvil.tscn")
const TableScene := preload("res://scenes/hub/departure/departure_table.tscn")
const _Tarvil := preload("res://scenes/hub/tarvil.gd")
const _HouseBuilder := preload("res://scenes/hub/house_builder.gd")
const _MapModel := preload("res://scenes/hub/departure/map_model.gd")
const _FIRST_MISSION := "mission_easy_01"
const _CAPSULE_RADIUS := 0.3

var _table: Control


func before_each() -> void:
	while TutorialManager.is_showing():  # left by the test of another scene
		TutorialManager._dismiss()
	get_tree().paused = false
	GameManager.new_game()
	GameManager.set_flag("tutorial_first_quest", true)
	SceneManager.clear_stack()


func after_each() -> void:
	SceneManager.clear_stack()
	_free_scene()


func _free_scene() -> void:
	var scene: Node = get_tree().current_scene
	if scene:
		scene.free()


func _get_town(id: String) -> TownData:
	for town in Towns.get_all():
		if town.id == id:
			return town
	return null


func _show(scene: PackedScene) -> Node:
	_free_scene()
	var node: Node = scene.instantiate()
	get_tree().root.add_child(node)
	get_tree().current_scene = node
	return node


func _open_towns() -> void:
	_table = _show(TableScene)
	_table.open_group(Departures.Group.TOWNS)


func _row_of(id: String) -> int:
	for i in range(_table._rows.size()):
		if _table._rows[i].departure.id == id:
			return i
	return -1


func _wait_for_scene(path: String) -> void:
	var deadline: int = Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline:
		var scene: Node = get_tree().current_scene
		if scene and scene.scene_file_path == path and not SceneManager.is_transitioning():
			return
		await get_tree().process_frame
	fail_test("%s never opened" % path)


func test_a_new_game_starts_in_the_first_town() -> void:
	assert_eq(Towns.get_current().id, Towns.FIRST)
	assert_true(Towns.is_visited(_get_town(Towns.FIRST)))
	assert_false(Towns.is_visited(_get_town("tarvil")))


func test_every_town_has_its_scene_and_the_roads_start_at_the_first() -> void:
	for town in Towns.get_all():
		assert_true(ResourceLoader.exists(town.scene_path), town.id)
	assert_eq(_get_town(Towns.FIRST).map_position, _MapModel.VILLAGE)


func test_an_unknown_town_in_a_save_is_the_first_town() -> void:
	GameManager.set_flag("current_town", "no_such_town")
	assert_eq(Towns.get_current().id, Towns.FIRST)


func test_tarvil_waits_for_the_first_mission() -> void:
	_open_towns()
	_table._select(_row_of("tarvil"))
	assert_eq(_table._action.text, "Locked")
	_table.set_out()
	assert_false(_table._leaving)
	GameManager.mark_mission_complete(_FIRST_MISSION)
	_table.open_group(Departures.Group.TOWNS)
	assert_eq(_table._get_selected_id(), "tarvil")
	assert_eq(_table._action.text, "Set out", "by road the first time")


func test_the_town_the_party_is_in_cannot_be_left_for() -> void:
	_open_towns()
	_table._select(_row_of(Towns.FIRST))
	_table.set_out()
	assert_false(_table._leaving)


func test_a_visited_town_stays_open() -> void:
	Towns.arrive("tarvil")
	assert_eq(Towns.get_lock_reason(_get_town("tarvil")), "")


func test_there_by_road_then_back_and_forth_by_teleport() -> void:
	GameManager.mark_mission_complete(_FIRST_MISSION)
	var gold: int = GameManager.gold
	var village: Node = _show(HubScene)
	village.use_station("departure")
	await _wait_for_scene(TableScene.resource_path)
	_table = get_tree().current_scene
	_table.open_group(Departures.Group.TOWNS, "tarvil")
	_table.set_out()
	await _wait_for_scene(TarvilScene.resource_path)
	assert_eq(Towns.get_current().id, "tarvil")
	assert_false(SceneManager.can_go_back(), "no town is left behind")
	assert_false(is_instance_valid(village))
	assert_string_contains(get_tree().current_scene._world_hud._toast.text, "teleport")
	get_tree().current_scene.use_station("departure")
	await _wait_for_scene(TableScene.resource_path)
	_table = get_tree().current_scene
	_table.open_group(Departures.Group.TOWNS)
	assert_eq(_table._get_selected_id(), Towns.FIRST)
	assert_eq(_table._action.text, "Teleport")
	_table.set_out()
	await _wait_for_scene(HubScene.resource_path)
	assert_eq(Towns.get_current().id, Towns.FIRST)
	_open_towns()
	_table._select(_row_of("tarvil"))
	assert_eq(_table._action.text, "Teleport")
	assert_eq(GameManager.gold, gold, "at no cost")


func test_a_save_keeps_the_town() -> void:
	Towns.arrive("tarvil")
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(SaveManager.snapshot_game()))
	assert_eq(SaveManager._describe_place({}), "Tarvil")
	GameManager.new_game()
	assert_eq(Towns.get_current().id, Towns.FIRST)
	SaveManager.restore_game(snapshot)
	assert_eq(Towns.get_current().id, "tarvil")
	assert_true(Towns.is_visited(_get_town("tarvil")))


func test_a_road_from_tarvil_goes_through_the_first_town() -> void:
	var tarvil: TownData = _get_town("tarvil")
	var first: TownData = _get_town(Towns.FIRST)
	var mine: MapLocationData = Departures.get_places()["old_mine"]
	var there: PackedVector2Array = _MapModel.get_route(tarvil, mine)
	assert_almost_eq(there[0], _MapModel.to_map(tarvil.map_position), Vector2.ONE * 0.01)
	assert_almost_eq(there[-1], _MapModel.to_map(mine.map_position), Vector2.ONE * 0.01)
	assert_eq(there.size(), 2 * _MapModel.ROAD_POINTS)
	assert_eq(_MapModel.get_route(first, mine), _MapModel.get_road(mine))
	assert_eq(_MapModel.get_route(tarvil, tarvil).size(), 0)
	assert_eq(_MapModel.get_route(tarvil, first).size(), _MapModel.ROAD_POINTS)


# ---------------------------------------------------------------------------
# Tarvil
# ---------------------------------------------------------------------------

func _is_blocked(town: Node3D, at: Vector3) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = _CAPSULE_RADIUS
	shape.height = 1.6
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis(), at + Vector3(0.0, 0.95, 0.0))
	query.collision_mask = 1
	query.exclude = [town._player.get_rid()]
	return not town.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func test_tarvil_can_be_walked_and_its_services_used() -> void:
	var town: Node3D = _show(TarvilScene)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_false(_is_blocked(town, town._get_spawn()), "the party arrives in the clear")
	assert_eq(town.nearest_station(town._get_spawn()), "")
	for station in _Tarvil.TARVIL_STATIONS:
		var front: Vector3 = Basis(Vector3.UP, station["yaw"]) * Vector3(0.0, 0.0, 1.6) + station["pos"]
		assert_eq(town.nearest_station(front), station["id"])
		assert_false(_is_blocked(town, front), "%s can be reached" % station["id"])
	var doors: int = 0
	for house in town._houses:
		var door: Vector3 = _HouseBuilder.door_position(house)
		if door == Vector3.INF:
			continue
		doors += 1
		var out: Vector3 = (house["root"] as Node3D).global_transform.basis.z
		for at in [door + out * 0.7, door, door - out * 0.8]:
			assert_false(_is_blocked(town, at), "the way through the door at %s" % door)
	assert_eq(doors, 12, "the houses of three sides of the square")


func test_the_ground_of_tarvil() -> void:
	var town: Node3D = _show(TarvilScene)
	assert_eq(town._get_ground_kind(0.0, 0.0), "cobble_tile", "the square")
	assert_eq(town._get_ground_kind(0.0, 14.0), "cobble_tile", "the quay")
	assert_eq(town._get_ground_kind(0.0, -13.0), "path_tile", "the north street")
	assert_eq(town._get_ground_kind(0.0, _Tarvil.QUAY_EDGE + 1.0), "", "the sea")


func test_tarvil_is_closed_by_the_sea_and_the_streets() -> void:
	var town: Node3D = _show(TarvilScene)
	await get_tree().physics_frame
	await get_tree().physics_frame
	for x in range(-17, 18):
		assert_true(_is_blocked(town, Vector3(x, 0.0, _Tarvil.QUAY_EDGE)), "the sea at x %d" % x)
	for z in [12.6, 14.0, 15.4]:
		for side in [-1.0, 1.0]:
			assert_true(_is_blocked(town, Vector3(side * _Tarvil.QUAY_HALF, 0.0, z)), "end of the quay")
	for street in town._get_streets():
		assert_true(_is_blocked(town, street * _Tarvil.BLOCK_AT))


func _count_spots(town: Node3D, file: String) -> int:
	var count: int = 0
	for node in town.find_children("*", "AudioStreamPlayer3D", true, false):
		if (node as SoundSpot).stream.resource_path.get_file() == file:
			count += 1
	return count


func test_each_town_has_its_own_sounds() -> void:
	var town: Node3D = _show(TarvilScene)
	assert_eq(AudioManager._surroundings, "harbour")
	assert_eq(_count_spots(town, "waves.ogg"), 2, "the sea")
	assert_eq(_count_spots(town, "fountain.ogg"), 0)
	town = _show(HubScene)
	assert_eq(AudioManager._surroundings, "", "no gulls on the first square")
	assert_eq(_count_spots(town, "waves.ogg"), 0)
	for file in ["fountain.ogg", "leaves.ogg", "tavern.ogg"]:
		assert_eq(_count_spots(town, file), 1, file)
	assert_eq(_count_spots(town, "fire.ogg"), 2, "the campfire and the forge")
