class_name MissionLauncher
extends RefCounted
## Helpers for the mission loop: departure table → mission dungeon → boss →
## exit → rewards. See docs/hub-and-missions.md ("Mission loop").
##
## The scene pushes live in departure_table.gd and dungeon_world.gd; the
## data building and the outcome rules are here so GUT can test them.
##
## build_battle_data() / resolve_encounter() launch a single mission battle
## with no dungeon. The game no longer does that; the VoxelGen combat test
## scene and the battle capture tool still do.

const _DungeonGenerator = preload("res://scripts/systems/dungeon/dungeon_generator.gd")

const DUNGEON_WORLD_SCENE := "res://scenes/dungeon_world/dungeon_world.tscn"
## Where dungeon_combat_bridge.gd loads encounters by id.
const ENCOUNTERS_DIR := "res://data/encounters/"

const BATTLE_MAP_ID := "forest_clearing"
const BATTLE_ARENA_CENTER := Vector3(128.0, 3.0, 145.0)


static func build_battle_data(
	mission: MissionData,
	encounter: EncounterData,
	party_grid_inventories: Dictionary
) -> Dictionary:
	## Builds the data dict that gets passed to battle.tscn via SceneManager.
	## Battle reads:
	##   - "encounter"          (EncounterData) required for combat setup
	##   - "map_id"             (String)        identifies battle map for bg setup
	##   - "fight_position"     (Vector3)       arena center / camera target
	##   - "grid_inventories"   (Dictionary)    char_id -> GridInventory; required
	##                                          for player entity construction
	## All four keys MUST be present. Adding a new field battle reads requires
	## adding it here AND updating the test.
	return {
		"encounter": encounter,
		"map_id": BATTLE_MAP_ID,
		"fight_position": BATTLE_ARENA_CENTER,
		"grid_inventories": party_grid_inventories,
	}


## Resolves the EncounterData a mission should run.
## - If mission.encounter_path is set and resolves to a valid EncounterData,
##   loads + returns that resource (mission designers fight EXACTLY the
##   roster they specified — no random spawn).
## - Otherwise falls back to the random generator using the mission's
##   enemy_count_min/max, display_name, and gold_reward.
##
## Each call returns a fresh EncounterData instance (or the loaded resource);
## callers shouldn't mutate it expecting isolation across calls.
static func resolve_encounter(mission: MissionData) -> EncounterData:
	if mission == null:
		return null
	if mission.encounter_path != "" and ResourceLoader.exists(mission.encounter_path):
		var loaded: Resource = load(mission.encounter_path)
		if loaded is EncounterData:
			return loaded as EncounterData
		push_warning("[MissionLauncher] %s loaded but is not EncounterData — falling back to random" % mission.encounter_path)
	return RandomEncounterGenerator.generate(
		mission.enemy_count_min,
		mission.enemy_count_max,
		mission.display_name,
		mission.gold_reward,
	)


## Encounter id (EncounterData file name without .tres) of the mission's boss,
## or "" when the mission has no encounter_path.
static func boss_encounter_id(mission: MissionData) -> String:
	if mission == null or mission.encounter_path.is_empty():
		return ""
	return mission.encounter_path.get_file().get_basename()


## True when the mission can start: it names a dungeon template that exists
## and a boss encounter that the dungeon can load. The combat bridge loads a
## boss by id from ENCOUNTERS_DIR, so the boss file must sit there.
static func can_launch(mission: MissionData) -> bool:
	if mission == null or mission.id.is_empty():
		return false
	if not _DungeonGenerator.has_template(mission.dungeon_template):
		return false
	var boss_id: String = boss_encounter_id(mission)
	return not boss_id.is_empty() \
		and mission.encounter_path == ENCOUNTERS_DIR + boss_id + ".tres" \
		and ResourceLoader.exists(mission.encounter_path)


## Unique dungeon id for one run of a mission.
static func make_run_id(mission: MissionData) -> String:
	return "%s_%d" % [mission.id, Time.get_ticks_usec()]


## Generates the mission's dungeon: the rooms come from its template, the BOSS
## room fights the mission's encounter. Returns null when the mission cannot
## launch. Pass rng_seed >= 0 for a deterministic layout (tests).
static func build_dungeon(mission: MissionData, run_id: String, rng_seed: int = -1) -> DungeonData:
	if not can_launch(mission):
		push_error("[MissionLauncher] Mission %s cannot launch (template '%s', boss '%s')" % [
			mission.id if mission else "<null>",
			mission.dungeon_template if mission else "",
			mission.encounter_path if mission else ""])
		return null
	return _DungeonGenerator.generate(mission.dungeon_template, run_id, rng_seed,
		boss_encounter_id(mission))


## Scene data for dungeon_world.tscn. dungeon_world reads "dungeon_id" and
## "quest_id" (empty here: a mission is not a quest), and "mission_id" to pay
## the mission's rewards when the party leaves after the boss.
static func build_dungeon_scene_data(mission: MissionData, run_id: String) -> Dictionary:
	return {
		"dungeon_id": run_id,
		"quest_id": "",
		"mission_id": mission.id,
	}


## What changes when the party leaves a mission dungeon. Returns:
##   - "complete": bool     mark the mission complete now
##   - "gold_awarded": int  gold to add
##   - "items": Array[ItemData]  items to give
## Rewards are paid once: a mission already in `already_completed` (replayed)
## gives nothing. Pure, so it is unit-testable.
static func compute_outcome(
	mission: MissionData,
	boss_defeated: bool,
	already_completed: Array,
) -> Dictionary:
	var no_items: Array[ItemData] = []
	var none: Dictionary = {"complete": false, "gold_awarded": 0, "items": no_items}
	if mission == null or not boss_defeated:
		return none
	if mission.id in already_completed:
		return none
	return {
		"complete": true,
		"gold_awarded": maxi(mission.gold_reward, 0),
		"items": mission.reward_items,
	}


## Applies compute_outcome() to GameManager: completion, gold and items. There is no
## XP (docs/decisions/2026-12-21-no-xp-progression-by-gold.md). Call it once the stash
## is open again: the ground of a dungeon is lost. Paid only once, the items go in the
## stash even when it is full.
## Returns the outcome it applied.
static func finish_mission(mission_id: String, boss_defeated: bool) -> Dictionary:
	var mission: MissionData = MissionDatabase.get_mission(mission_id)
	var outcome: Dictionary = compute_outcome(mission, boss_defeated,
		GameManager.completed_missions)
	if not outcome.complete:
		return outcome
	GameManager.mark_mission_complete(mission.id)
	if outcome.gold_awarded > 0:
		GameManager.add_gold(outcome.gold_awarded)
	var items: Array = outcome.items
	for i in range(items.size()):
		var item: ItemData = items[i]
		if GameManager.receive_item(item).is_empty():
			GameManager.party.force_add_to_stash(item)
	DebugLogger.log_info("[MissionLauncher] Mission '%s' complete (gold=%d, items=%d)" % [
		mission.id, outcome.gold_awarded, items.size()], "MissionLauncher")
	return outcome
