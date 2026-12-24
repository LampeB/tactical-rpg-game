extends GutTest
## Saving inside a dungeon and loading reopens the same run at the same place
## (decision: load returns to the dungeon, same room). The run is saved as a
## generator recipe plus progress; see docs/save-system.md "Dungeon run".

const _DungeonGenerator = preload("res://scripts/systems/dungeon/dungeon_generator.gd")
const _MissionLauncher = preload("res://scripts/utils/mission_launcher.gd")
const DungeonWorldScene = preload("res://scenes/dungeon_world/dungeon_world.tscn")

var _mission: MissionData


func before_each() -> void:
	GameManager.new_game()
	_mission = preload("res://data/missions/mission_easy_01.tres")


func after_each() -> void:
	DungeonManager.take_pending_run()
	DungeonManager.set_run_owner(null)


func _layout(dd: DungeonData) -> Array:
	var out: Array = []
	for rd in dd.rooms:
		out.append([rd.id, rd.room_type, rd.grid_position, rd.footprint, rd.encounter_id,
			rd.connections.duplicate(), rd.combat_cells.size()])
	return out


func _open_world(run_id: String, rng_seed: int) -> Node3D:
	var dw: Node3D = DungeonWorldScene.instantiate()
	add_child_autofree(dw)
	await get_tree().process_frame
	DungeonManager.register_generated_dungeon(_MissionLauncher.build_dungeon(_mission, run_id, rng_seed))
	dw.receive_data(_MissionLauncher.build_dungeon_scene_data(_mission, run_id))
	return dw


func _room_of_type(dd: DungeonData, room_type: int) -> RoomData:
	for rd in dd.rooms:
		if rd.room_type == room_type:
			return rd
	return null


# === Generator recipe ===

func test_same_recipe_rebuilds_the_same_layout() -> void:
	var a: DungeonData = _DungeonGenerator.generate("garden", "run_a", 1234, "encounter_troll")
	var b: DungeonData = _DungeonGenerator.generate("garden", "run_a", 1234, "encounter_troll")
	assert_eq(_layout(a), _layout(b))


func test_random_seed_is_recorded_and_replays() -> void:
	var a: DungeonData = _DungeonGenerator.generate("basement", "run_b", -1, "encounter_wolves")
	assert_eq(a.generator_template, "basement")
	assert_eq(a.generator_boss, "encounter_wolves")
	assert_true(a.generator_seed >= 0, "the drawn seed is stored")
	var b: DungeonData = _DungeonGenerator.generate(a.generator_template, "run_b",
		a.generator_seed, a.generator_boss)
	assert_eq(_layout(a), _layout(b))


# === Snapshot and resume ===

func test_snapshot_is_empty_without_a_dungeon() -> void:
	assert_eq(DungeonManager.snapshot_active_run(), {})


func test_resume_puts_the_party_back_with_its_progress() -> void:
	var dw: Node3D = await _open_world("run_save", 21)
	var dd: DungeonData = dw._dungeon_data
	var boss: RoomData = _room_of_type(dd, Enums.RoomType.BOSS)
	var junction: RoomData = _room_of_type(dd, Enums.RoomType.JUNCTION)
	assert_not_null(junction)
	# Progress: boss beaten, a room revealed and spent, a shrine bonus, loot.
	dw._cleared_rooms[boss.id] = true
	dw._minimap.reveal_room(junction.id)
	dw._minimap.set_room_used(boss.id)
	dw._dungeon_modifiers["atk_mult"] = 1.25
	dw._room_loot[junction.id] = [ItemUpgradeSystem.create_upgraded_item(ItemDatabase.get_item("sword_common"))]
	dw._player.position = dw._room_world_pos(junction.id) + Vector3(0.5, 1.0, 0.0)
	dw._current_room_id = junction.id

	assert_eq(SaveManager._describe_place(DungeonManager.snapshot_active_run()), _mission.display_name)
	# Through DungeonManager and JSON, as SaveManager does.
	var run: Dictionary = JSON.parse_string(JSON.stringify(DungeonManager.snapshot_active_run()))
	assert_eq(str(run.dungeon_id), "run_save")
	assert_eq(str(run.mission_id), _mission.id)
	assert_eq(str(run.generator.template), _mission.dungeon_template)

	# Forget the in-memory dungeon: resume must rebuild it from the recipe.
	DungeonManager._generated_dungeons.erase("run_save")
	var dw2: Node3D = DungeonWorldScene.instantiate()
	add_child_autofree(dw2)
	await get_tree().process_frame
	dw2.receive_data({"resume_run": run})

	assert_eq(_layout(dw2._dungeon_data), _layout(dd), "same rooms after a load")
	assert_eq(dw2._current_room_id, junction.id, "same room")
	assert_almost_eq(dw2._player.position.x, dw._player.position.x, 0.01)
	assert_true(dw2._cleared_rooms.has(boss.id), "beaten boss stays beaten")
	assert_true(dw2._minimap.is_room_used(boss.id))
	assert_true(junction.id in dw2._minimap.get_revealed_ids())
	assert_almost_eq(float(dw2._dungeon_modifiers["atk_mult"]), 1.25, 0.001)
	assert_eq(dw2._room_loot[junction.id].size(), 1)
	assert_eq(dw2._room_loot[junction.id][0].rarity, Enums.Rarity.UNCOMMON)
	assert_eq(dw2._mission_id, _mission.id, "leaving still pays the mission")
	# Leaving after the resumed boss pays the mission.
	var gold_before: int = GameManager.gold
	assert_false(SceneManager.can_go_back())
	dw2._do_exit_leave()
	assert_true(GameManager.is_mission_complete(_mission.id))
	assert_eq(GameManager.gold, gold_before + _mission.gold_reward)


func test_an_older_save_holds_bare_ids_in_its_chests() -> void:
	var dw: Node3D = await _open_world("run_ids", 8)
	var run: Dictionary = dw.snapshot_run()
	run["room_loot"] = {"some_room": ["potion_common"]}
	dw.apply_run_state(run)
	assert_eq(dw._room_loot["some_room"][0].id, "potion_common")


func test_resume_outside_the_saved_room_falls_back_to_its_centre() -> void:
	# An edited template can move the saved room: the party must not stand
	# outside every floor.
	var dw: Node3D = await _open_world("run_moved", 8)
	var junction: RoomData = _room_of_type(dw._dungeon_data, Enums.RoomType.JUNCTION)
	var run: Dictionary = dw.snapshot_run()
	run["current_room_id"] = junction.id
	run["player_position"] = [9999.0, 1.0, 9999.0]
	dw.apply_run_state(run)
	assert_eq(dw._current_room_id, junction.id)
	assert_true(dw._current_cell.x >= 0, "inside the saved room")
	assert_almost_eq(dw._player.position.x, dw._room_world_pos(junction.id).x, 0.01)


func test_authored_dungeon_resumes_without_a_recipe() -> void:
	var dw: Node3D = DungeonWorldScene.instantiate()
	add_child_autofree(dw)
	await get_tree().process_frame
	dw.receive_data({"dungeon_id": "atalake_manor", "quest_id": "atalake_investigation"})
	var run: Dictionary = dw.snapshot_run()
	assert_eq(run.generator, {}, "authored dungeons are on disk")
	assert_true(DungeonManager.restore_run_dungeon(run))


func test_unknown_run_cannot_be_restored() -> void:
	assert_false(DungeonManager.restore_run_dungeon({}))
	assert_false(DungeonManager.restore_run_dungeon({"dungeon_id": "no_such_dungeon"}))


func test_empty_receive_data_keeps_the_dungeon() -> void:
	# Returning from the Esc menu's Settings or Save screens passes {}: the
	# dungeon must stay as it was (the 2026-12-19 known bug was the legacy
	# dungeon_scene.gd; dungeon_world keeps its state).
	var dw: Node3D = await _open_world("run_esc", 4)
	var rooms_before: int = dw._dungeon_data.rooms.size()
	var room_before: String = dw._current_room_id
	dw.receive_data({})
	assert_not_null(dw._dungeon_data)
	assert_eq(dw._dungeon_data.rooms.size(), rooms_before)
	assert_eq(dw._current_room_id, room_before)
	assert_eq(dw._mission_id, _mission.id)


# === SaveManager ===

func test_save_data_carries_the_open_run_and_load_queues_it() -> void:
	var dw: Node3D = await _open_world("run_sm", 8)
	var data: Dictionary = SaveManager._serialize()
	assert_eq(int(data.version), SaveManager.SAVE_VERSION)
	assert_eq(str(data.dungeon_run.dungeon_id), "run_sm")
	SaveManager._deserialize(JSON.parse_string(JSON.stringify(data)))
	var run: Dictionary = DungeonManager.take_pending_run()
	assert_eq(str(run.dungeon_id), "run_sm", "the hub will reopen this run")
	assert_eq(DungeonManager.take_pending_run(), {}, "taken once")


func test_save_in_the_hub_has_no_run() -> void:
	var data: Dictionary = SaveManager._serialize()
	assert_eq(data.dungeon_run, {})
	SaveManager._deserialize(JSON.parse_string(JSON.stringify(data)))
	assert_eq(DungeonManager.take_pending_run(), {})


func test_v11_save_without_run_loads_in_the_hub() -> void:
	var data: Dictionary = SaveManager._serialize()
	data.erase("dungeon_run")
	data["version"] = 11
	SaveManager._deserialize(JSON.parse_string(JSON.stringify(data)))
	assert_eq(DungeonManager.take_pending_run(), {})


func test_corrupt_run_is_ignored() -> void:
	var data: Dictionary = SaveManager._serialize()
	data["dungeon_run"] = null
	SaveManager._deserialize(data)
	assert_eq(DungeonManager.take_pending_run(), {})


func test_new_game_drops_a_pending_run() -> void:
	DungeonManager.set_pending_run({"dungeon_id": "run_x"})
	GameManager.new_game()
	assert_eq(DungeonManager.take_pending_run(), {})
