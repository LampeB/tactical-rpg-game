extends GutTest
## Mission loop: a mission generates its dungeon with the mission's boss, and
## leaving after the boss pays the rewards once (MissionLauncher).

const _MissionLauncher = preload("res://scripts/utils/mission_launcher.gd")
const _DungeonGenerator = preload("res://scripts/systems/dungeon/dungeon_generator.gd")
const _DungeonWorld = preload("res://scenes/dungeon_world/dungeon_world.gd")

var _mission: MissionData


func before_each() -> void:
	GameManager.new_game()
	_mission = preload("res://data/missions/mission_easy_01.tres")


func _boss_rooms(dungeon: DungeonData) -> Array:
	var bosses: Array = []
	for rd in dungeon.rooms:
		if rd.room_type == Enums.RoomType.BOSS:
			bosses.append(rd)
	return bosses


# === Dungeon generation ===

func test_boss_encounter_id_is_the_encounter_file_name() -> void:
	assert_eq(_MissionLauncher.boss_encounter_id(_mission), "encounter_wolf_pack")
	assert_eq(_MissionLauncher.boss_encounter_id(MissionData.new()), "")
	assert_eq(_MissionLauncher.boss_encounter_id(null), "")


func test_mission_dungeon_has_one_boss_with_the_mission_encounter() -> void:
	var dungeon: DungeonData = _MissionLauncher.build_dungeon(_mission, "run_a", 7)
	assert_not_null(dungeon)
	assert_eq(dungeon.id, "run_a")
	var bosses: Array = _boss_rooms(dungeon)
	assert_eq(bosses.size(), 1, "a mission dungeon ends in exactly one boss room")
	assert_eq(bosses[0].encounter_id, "encounter_wolf_pack")


func test_mission_boss_overrides_the_template_boss() -> void:
	# The garden template has its own boss (minotaur); the mission's wins.
	var m: MissionData = _mission.duplicate()
	m.dungeon_template = "garden"
	m.encounter_path = "res://data/encounters/encounter_troll.tres"
	var bosses: Array = _boss_rooms(_MissionLauncher.build_dungeon(m, "run_b", 3))
	assert_eq(bosses.size(), 1)
	assert_eq(bosses[0].encounter_id, "encounter_troll")


func test_template_boss_kept_without_override() -> void:
	# Quest dungeons call generate() without a boss and keep the template's.
	var dungeon: DungeonData = _DungeonGenerator.generate("garden", "run_c", 3)
	assert_eq(_boss_rooms(dungeon)[0].encounter_id, "encounter_minotaur")


func test_mission_without_template_cannot_launch() -> void:
	var m: MissionData = _mission.duplicate()
	m.dungeon_template = ""
	assert_false(_MissionLauncher.can_launch(m))


func test_mission_with_missing_boss_cannot_launch() -> void:
	var m: MissionData = _mission.duplicate()
	m.encounter_path = "res://data/encounters/this_file_does_not_exist.tres"
	assert_false(_MissionLauncher.can_launch(m))


func test_scene_data_carries_run_and_mission_ids() -> void:
	var data: Dictionary = _MissionLauncher.build_dungeon_scene_data(_mission, "run_e")
	assert_eq(data.dungeon_id, "run_e")
	assert_eq(data.mission_id, _mission.id)
	assert_eq(data.quest_id, "", "a mission is not a quest")


func test_run_ids_start_with_the_mission_id() -> void:
	assert_true(_MissionLauncher.make_run_id(_mission).begins_with(_mission.id + "_"))


func test_exit_stays_sealed_until_the_mission_boss_is_cleared() -> void:
	var dungeon: DungeonData = _MissionLauncher.build_dungeon(_mission, "run_f", 11)
	var boss: RoomData = _boss_rooms(dungeon)[0]
	assert_false(_DungeonWorld.is_boss_defeated(dungeon.rooms, {}))
	assert_true(_DungeonWorld.is_boss_defeated(dungeon.rooms, {boss.id: true}))


# === Outcome ===

func test_outcome_first_clear_pays_gold() -> void:
	var outcome: Dictionary = _MissionLauncher.compute_outcome(_mission, true, [])
	assert_true(outcome.complete)
	assert_eq(outcome.gold_awarded, _mission.gold_reward)
	assert_eq(outcome.items, _mission.reward_items)


func test_outcome_without_boss_pays_nothing() -> void:
	var outcome: Dictionary = _MissionLauncher.compute_outcome(_mission, false, [])
	assert_false(outcome.complete)
	assert_eq(outcome.gold_awarded, 0)
	assert_true(outcome.items.is_empty())


func test_outcome_replay_pays_nothing() -> void:
	var outcome: Dictionary = _MissionLauncher.compute_outcome(_mission, true, [_mission.id])
	assert_false(outcome.complete)
	assert_eq(outcome.gold_awarded, 0)
	assert_true(outcome.items.is_empty())


func test_outcome_other_completed_missions_do_not_block() -> void:
	assert_true(_MissionLauncher.compute_outcome(_mission, true, ["other"]).complete)


func test_outcome_null_mission_is_a_no_op() -> void:
	assert_false(_MissionLauncher.compute_outcome(null, true, []).complete)


func test_finish_mission_applies_rewards_once() -> void:
	var gold_before: int = GameManager.gold
	_MissionLauncher.finish_mission(_mission.id, true)
	assert_true(GameManager.is_mission_complete(_mission.id))
	assert_eq(GameManager.gold, gold_before + _mission.gold_reward)
	assert_false(GameManager.has_flag("mission_%s_xp_awarded" % _mission.id), "no XP any more")
	_MissionLauncher.finish_mission(_mission.id, true)
	assert_eq(GameManager.gold, gold_before + _mission.gold_reward, "replay pays no gold")


func test_every_mission_gives_one_spatial_rune() -> void:
	var missions: Array = MissionDatabase.get_all()
	assert_gt(missions.size(), 0)
	for i in range(missions.size()):
		var mission: MissionData = missions[i]
		var runes: Array = mission.reward_items.filter(func(item: ItemData) -> bool:
			return item.id == Constants.SPATIAL_RUNE_ITEM_ID)
		assert_eq(runes.size(), 1, mission.id)


func test_finish_mission_gives_its_rune_once() -> void:
	var before: int = GameManager.party.count_runes()
	var outcome: Dictionary = _MissionLauncher.finish_mission(_mission.id, true)
	assert_eq(outcome.items, _mission.reward_items)
	assert_eq(GameManager.party.count_runes(), before + 1)
	_MissionLauncher.finish_mission(_mission.id, true)
	assert_eq(GameManager.party.count_runes(), before + 1, "a replay gives none")


func test_two_runes_do_not_merge() -> void:
	# The Weaver counts the base rune only: a merged one would be lost.
	var rune: ItemData = ItemDatabase.get_item(Constants.SPATIAL_RUNE_ITEM_ID)
	assert_false(ItemUpgradeSystem.can_upgrade(rune, rune))
	var sword: ItemData = ItemDatabase.get_item("sword_common")
	assert_true(ItemUpgradeSystem.can_upgrade(sword, sword), "the others still do")


func test_a_full_stash_does_not_lose_the_rune() -> void:
	while GameManager.party.add_to_stash(ItemDatabase.get_item("potion_common")):
		pass
	var before: int = GameManager.party.count_runes()
	_MissionLauncher.finish_mission(_mission.id, true)
	assert_eq(GameManager.party.count_runes(), before + 1)


func test_finish_mission_without_boss_changes_nothing() -> void:
	var gold_before: int = GameManager.gold
	var runes_before: int = GameManager.party.count_runes()
	_MissionLauncher.finish_mission(_mission.id, false)
	assert_eq(GameManager.party.count_runes(), runes_before)
	assert_false(GameManager.is_mission_complete(_mission.id))
	assert_eq(GameManager.gold, gold_before)


func test_can_launch_requires_the_boss_where_the_bridge_loads_it() -> void:
	# dungeon_combat_bridge loads bosses by id from ENCOUNTERS_DIR: a boss file
	# anywhere else would leave the exit sealed forever.
	var m: MissionData = _mission.duplicate()
	m.encounter_path = "res://data/missions/mission_easy_01.tres"
	assert_false(_MissionLauncher.can_launch(m))


# === dungeon_world wiring ===

func test_leaving_the_mission_dungeon_after_the_boss_pays_the_mission() -> void:
	# The real scene: receive_data keeps mission_id, the exit pays on Leave.
	assert_false(SceneManager.can_go_back(),
		"pop_scene on Leave must not swap the test runner's scene")
	var dw: Node3D = (load("res://scenes/dungeon_world/dungeon_world.tscn") as PackedScene).instantiate()
	add_child_autofree(dw)
	await get_tree().process_frame
	var dungeon: DungeonData = _MissionLauncher.build_dungeon(_mission, "run_wire", 5)
	DungeonManager.register_generated_dungeon(dungeon)
	dw.receive_data(_MissionLauncher.build_dungeon_scene_data(_mission, "run_wire"))
	var gold_before: int = GameManager.gold
	var stash_before: int = GameManager.party.stash.size()
	assert_true(GameManager.party.is_stash_closed, "the case that matters: still in the dungeon")
	dw._cleared_rooms[_boss_rooms(dungeon)[0].id] = true
	dw._do_exit_leave()
	assert_true(GameManager.is_mission_complete(_mission.id))
	assert_eq(GameManager.party.stash.size(), stash_before + _mission.reward_items.size(),
		"its items wait in the stash of the village, not on the ground left behind")
	assert_eq(GameManager.gold, gold_before + _mission.gold_reward)


func test_leaving_without_the_boss_pays_nothing() -> void:
	assert_false(SceneManager.can_go_back())
	var dw: Node3D = (load("res://scenes/dungeon_world/dungeon_world.tscn") as PackedScene).instantiate()
	add_child_autofree(dw)
	await get_tree().process_frame
	var dungeon: DungeonData = _MissionLauncher.build_dungeon(_mission, "run_wire2", 5)
	DungeonManager.register_generated_dungeon(dungeon)
	dw.receive_data(_MissionLauncher.build_dungeon_scene_data(_mission, "run_wire2"))
	dw._do_exit_leave()
	assert_false(GameManager.is_mission_complete(_mission.id))


func test_has_boss_room() -> void:
	var dungeon: DungeonData = _MissionLauncher.build_dungeon(_mission, "run_g", 2)
	assert_true(_DungeonWorld.has_boss_room(dungeon.rooms))
	assert_false(_DungeonWorld.has_boss_room([]), "no data: no boss, no pay")


func test_leaving_a_mission_dungeon_without_a_boss_room_pays_nothing() -> void:
	# Mission data that slipped past can_launch: no BOSS room, nothing paid.
	assert_false(SceneManager.can_go_back())
	var dw: Node3D = (load("res://scenes/dungeon_world/dungeon_world.tscn") as PackedScene).instantiate()
	add_child_autofree(dw)
	await get_tree().process_frame
	var dungeon: DungeonData = _DungeonGenerator.generate("basement", "run_noboss", 5)
	assert_false(_DungeonWorld.has_boss_room(dungeon.rooms), "basement has no boss of its own")
	DungeonManager.register_generated_dungeon(dungeon)
	dw.receive_data(_MissionLauncher.build_dungeon_scene_data(_mission, "run_noboss"))
	var gold_before: int = GameManager.gold
	dw._do_exit_leave()
	assert_false(GameManager.is_mission_complete(_mission.id))
	assert_eq(GameManager.gold, gold_before)
