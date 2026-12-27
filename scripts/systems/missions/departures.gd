class_name Departures
extends RefCounted
## Everything the party can leave the village for, in one form: missions, story
## quests, guild contracts and the other towns, with their place on the map.
## See docs/hub-and-missions.md, "Departure table".

const _DungeonGenerator := preload("res://scripts/systems/dungeon/dungeon_generator.gd")
const _Loader := preload("res://scripts/utils/resource_loader_helper.gd")
const _PLACES_DIR := "res://data/map_locations/"
const _DUNGEONS_DIR := "res://data/dungeons/"
const _ENEMIES_DIR := "res://data/enemies/"

enum Group { MISSIONS, STORY, CONTRACTS, TOWNS }
enum State { LOCKED, OPEN, ACTIVE, DONE, HERE }  ## HERE: the town the party is in


## One line of the departure table.
class Departure:
	var id: String
	var group: Group
	var state: State
	var title: String
	var part: String = ""  ## current part of a quest told in several
	var text: String
	var lock_reason: String = ""
	var place: MapLocationData = null  ## null: nothing to travel to
	var dungeon_id: String = ""  ## authored dungeon or template
	var difficulty: int = 0  ## 0: unknown
	var enemies: Array[EnemyData] = []  ## the boss fight, or who is hunted
	var goals: Array[String] = []
	var goals_done: Array[bool] = []  ## one per goal
	var gold: int = 0
	var items: Array[ItemData] = []
	var mission: MissionData = null
	var quest: QuestData = null
	var town: TownData = null


static var _places: Dictionary = {}  # id -> MapLocationData


static func get_places() -> Dictionary:
	if _places.is_empty():
		_places = _Loader.load_dir(_PLACES_DIR, "Departures")
	return _places


static func list_group(group: Group) -> Array[Departure]:
	match group:
		Group.MISSIONS:
			return _list_missions()
		Group.TOWNS:
			return _list_towns()
	return _list_quests(group)


## All that stands on the relief map: the places of the dungeons and the towns.
static func get_map_places() -> Array:
	return get_places().values() + Towns.get_all()


## True when the party can leave for it now.
static func can_set_out(departure: Departure) -> bool:
	if departure.state == State.LOCKED or departure.place == null:
		return false
	if departure.mission:
		return MissionLauncher.can_launch(departure.mission)
	if departure.town:
		return departure.state == State.OPEN
	return departure.state != State.DONE


## Accepts the quest if needed and readies the dungeon. Returns the scene data
## for MissionLauncher.DUNGEON_WORLD_SCENE, empty when it cannot be built.
## Not for a town: Towns.travel_to().
static func prepare(departure: Departure) -> Dictionary:
	if departure.mission:
		return _prepare_mission(departure.mission)
	var run_id: String = departure.dungeon_id
	if not ResourceLoader.exists(_DUNGEONS_DIR + run_id + ".tres"):
		# The prefix ties the run to its quest (QuestManager._on_dungeon_completed).
		run_id = "%s_%d" % [departure.quest.id, Time.get_ticks_usec()]
		if not _register(_generate(departure.dungeon_id, run_id), departure.id):
			return {}
	if departure.state == State.OPEN:
		QuestManager.accept_quest(departure.quest.id)
	return {"dungeon_id": run_id, "quest_id": departure.quest.id}


static func _prepare_mission(mission: MissionData) -> Dictionary:
	var run_id: String = MissionLauncher.make_run_id(mission)
	if not _register(MissionLauncher.build_dungeon(mission, run_id), mission.id):
		return {}
	return MissionLauncher.build_dungeon_scene_data(mission, run_id)


static func _generate(template: String, run_id: String) -> DungeonData:
	return _DungeonGenerator.generate(template, run_id) if _DungeonGenerator.has_template(template) else null


static func _register(dungeon: DungeonData, departure_id: String) -> bool:
	if dungeon == null:
		DebugLogger.log_error("No dungeon for '%s'" % departure_id, "Departures")
		return false
	DungeonManager.register_generated_dungeon(dungeon)
	return true


# ---------------------------------------------------------------------------
# Missions
# ---------------------------------------------------------------------------

static func _list_missions() -> Array[Departure]:
	var missions: Array = MissionDatabase.get_all()
	missions.sort_custom(func(a: MissionData, b: MissionData) -> bool:
		return a.recommended_level < b.recommended_level)
	var result: Array[Departure] = []
	for i in range(missions.size()):
		result.append(_describe_mission(missions[i]))
	return result


static func _describe_mission(mission: MissionData) -> Departure:
	var departure := Departure.new()
	departure.id = mission.id
	departure.group = Group.MISSIONS
	departure.mission = mission
	departure.title = mission.display_name
	departure.text = mission.summary
	departure.lock_reason = MissionDatabase.get_lock_reason(mission)
	departure.place = get_places().get(mission.map_location_id)
	departure.dungeon_id = mission.dungeon_template
	departure.difficulty = mission.recommended_level
	departure.gold = mission.gold_reward
	departure.items = mission.reward_items
	departure.enemies = _get_boss_enemies(mission)
	if GameManager.is_mission_complete(mission.id):
		departure.state = State.DONE
	elif MissionDatabase.is_unlocked(mission):
		departure.state = State.OPEN
	else:
		departure.state = State.LOCKED
	return departure


## Enemies of the mission's boss fight, in the order of its encounter.
static func _get_boss_enemies(mission: MissionData) -> Array[EnemyData]:
	var result: Array[EnemyData] = []
	if mission.encounter_path.is_empty() or not ResourceLoader.exists(mission.encounter_path):
		return result
	var encounter: EncounterData = load(mission.encounter_path) as EncounterData
	if encounter:
		for enemy in encounter.enemies:
			result.append(enemy)
	return result


# ---------------------------------------------------------------------------
# Towns
# ---------------------------------------------------------------------------

static func _list_towns() -> Array[Departure]:
	var result: Array[Departure] = []
	var towns: Array[TownData] = Towns.get_all()
	for i in range(towns.size()):
		result.append(_describe_town(towns[i]))
	return result


static func _describe_town(town: TownData) -> Departure:
	var departure := Departure.new()
	departure.id = town.id
	departure.group = Group.TOWNS
	departure.town = town
	departure.title = town.display_name
	departure.text = town.summary
	departure.place = town
	departure.lock_reason = Towns.get_lock_reason(town)
	if town == Towns.get_current():
		departure.state = State.HERE
	elif departure.lock_reason.is_empty():
		departure.state = State.OPEN
	else:
		departure.state = State.LOCKED
	return departure


# ---------------------------------------------------------------------------
# Quests: the story, and the guild's contracts (repeatable)
# ---------------------------------------------------------------------------

## In progress first, then available, then the finished story quests.
static func _list_quests(group: Group) -> Array[Departure]:
	var result: Array[Departure] = []
	var quests: Array = QuestManager.get_active_quests()
	quests.append_array(QuestManager.get_available_quests())
	quests.append_array(QuestManager.get_completed_quests())
	for i in range(quests.size()):
		var quest: QuestData = quests[i]
		if quest.is_repeatable == (group == Group.CONTRACTS):
			result.append(_describe_quest(quest, group))
	return result


static func _describe_quest(quest: QuestData, group: Group) -> Departure:
	var departure := Departure.new()
	departure.id = quest.id
	departure.group = group
	departure.quest = quest
	departure.title = quest.display_name
	departure.text = quest.description
	departure.state = State.OPEN
	if QuestManager.is_quest_active(quest.id):
		departure.state = State.ACTIVE
	elif QuestManager.is_quest_completed(quest.id):
		departure.state = State.DONE
	departure.dungeon_id = QuestManager.get_active_dungeon_template(quest.id)
	departure.place = _find_place(departure.dungeon_id)
	var objectives: Array = quest.objectives
	if quest.phases.is_empty():
		departure.gold = quest.reward_gold
		departure.items = quest.reward_items
	else:
		var phase: QuestPhaseData = quest.phases[QuestManager.get_quest_phase_index(quest.id)]
		objectives = phase.objectives
		departure.part = phase.display_name
		departure.text = phase.description
		for part in quest.phases:
			departure.gold += part.reward_gold
			departure.items.append_array(part.reward_items)
	_describe_objectives(departure, objectives)
	return departure


static func _describe_objectives(departure: Departure, objectives: Array) -> void:
	for i in range(objectives.size()):
		var objective: QuestObjective = objectives[i]
		var goal: String = objective.description
		var progress: int = QuestManager.get_objective_progress(departure.quest.id, i)
		if departure.state == State.ACTIVE and objective.target_count > 1:
			goal += " (%d / %d)" % [progress, objective.target_count]
		departure.goals.append(goal)
		departure.goals_done.append(departure.state == State.DONE
			or (departure.state == State.ACTIVE and progress >= objective.target_count))
		var hunted: bool = objective.objective_type in [
			QuestObjective.ObjectiveType.KILL, QuestObjective.ObjectiveType.DEFEAT_BOSS]
		# The story keeps its monsters for later.
		if hunted and departure.group == Group.CONTRACTS:
			_add_enemy(departure, objective.target_id)


static func _add_enemy(departure: Departure, enemy_id: String) -> void:
	var path: String = _ENEMIES_DIR + enemy_id + ".tres"
	if ResourceLoader.exists(path):
		departure.enemies.append(load(path))


static func _find_place(dungeon_id: String) -> MapLocationData:
	if dungeon_id.is_empty():
		return null
	var places: Dictionary = get_places()
	for id in places:
		if places[id].dungeon_id == dungeon_id:
			return places[id]
	return null
