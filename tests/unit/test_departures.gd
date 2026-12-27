extends GutTest
## Departures: missions, story quests and contracts in one form, each with its
## place on the map (docs/hub-and-missions.md, "Departure table").

const _MapModel := preload("res://scenes/hub/departure/map_model.gd")
const _DungeonGenerator := preload("res://scripts/systems/dungeon/dungeon_generator.gd")

var _saved_completed: Array[String] = []
var _saved_flags: Dictionary = {}


func before_each() -> void:
	_saved_completed = GameManager.completed_missions.duplicate()
	_saved_flags = GameManager.story_flags.duplicate()
	GameManager.completed_missions.clear()
	GameManager.story_flags = {}
	GameManager.set_flag("tutorial_first_quest", true)


func after_each() -> void:
	GameManager.completed_missions = _saved_completed
	GameManager.story_flags = _saved_flags


func _find(group: Departures.Group, id: String) -> Departures.Departure:
	for departure in Departures.list_group(group):
		if departure.id == id:
			return departure
	return null


func test_missions_come_by_difficulty_with_their_state() -> void:
	GameManager.completed_missions.append("mission_easy_01")
	var missions: Array[Departures.Departure] = Departures.list_group(Departures.Group.MISSIONS)
	assert_eq(missions.map(func(m: Departures.Departure) -> String: return m.id),
		["mission_easy_01", "mission_medium_01", "mission_hard_01"])
	assert_eq(missions.map(func(m: Departures.Departure) -> int: return m.state),
		[Departures.State.DONE, Departures.State.OPEN, Departures.State.LOCKED])
	assert_true(Departures.can_set_out(missions[0]), "a finished mission can be replayed")
	assert_true(Departures.can_set_out(missions[1]))
	assert_false(Departures.can_set_out(missions[2]))
	assert_eq(missions[2].lock_reason, "Complete first: Bandit Camp Raid")


func test_a_mission_announces_its_items() -> void:
	var wolves: Departures.Departure = _find(Departures.Group.MISSIONS, "mission_easy_01")
	assert_eq(wolves.items.size(), 1)
	assert_eq(wolves.items[0].id, Constants.SPATIAL_RUNE_ITEM_ID)


func test_every_mission_has_a_place_of_its_own() -> void:
	for mission in Departures.list_group(Departures.Group.MISSIONS):
		assert_not_null(mission.place, "%s is on the map" % mission.id)
		assert_gt(mission.enemies.size(), 0, "%s shows its boss" % mission.id)


func test_every_contract_has_a_place_and_can_be_left_for() -> void:
	var contracts: Array[Departures.Departure] = Departures.list_group(Departures.Group.CONTRACTS)
	assert_eq(contracts.size(), 6)
	for contract in contracts:
		assert_true(contract.quest.is_repeatable)
		assert_not_null(contract.place, "%s is on the map" % contract.id)
		assert_true(Departures.can_set_out(contract))


func test_every_part_of_a_quest_with_a_dungeon_has_a_place() -> void:
	var known: Array = Departures.get_places().values().map(
		func(place: MapLocationData) -> String: return place.dungeon_id)
	var quests: Array = QuestManager.get_available_quests()
	for i in range(quests.size()):
		var quest: QuestData = quests[i]
		var dungeons: Array = [quest.dungeon_template]
		for phase in quest.phases:
			dungeons.append(phase.dungeon_template)
		for dungeon in dungeons:
			assert_true(dungeon.is_empty() or dungeon in known, "%s: %s is on the map" % [quest.id, dungeon])


func test_a_mission_without_a_place_cannot_be_left_for() -> void:
	var lost: Departures.Departure = _find(Departures.Group.MISSIONS, "mission_easy_01")
	lost.place = null
	assert_false(Departures.can_set_out(lost))


func test_places_are_on_the_map_with_a_known_model() -> void:
	var places: Array = Departures.get_map_places()
	for i in range(places.size()):
		var place: MapLocationData = places[i]
		var id: String = place.id
		assert_true(Rect2(0, 0, 1, 1).has_point(place.map_position), "%s is on the map" % id)
		assert_true(_MapModel.LANDMARKS.has(place.landmark), "%s has a model" % id)
		if not place.dungeon_id.is_empty():
			var authored: bool = ResourceLoader.exists("res://data/dungeons/%s.tres" % place.dungeon_id)
			assert_true(authored or _DungeonGenerator.has_template(place.dungeon_id), "%s has its dungeon" % id)


func test_story_follows_the_part_in_progress() -> void:
	var murder: Departures.Departure = _find(Departures.Group.STORY, "atalake_investigation")
	assert_eq(murder.state, Departures.State.OPEN)
	assert_eq(murder.place.id, "atalake_manor")
	assert_eq(murder.gold, 50, "what all its parts pay")
	assert_eq(murder.enemies.size(), 0, "the story keeps its monsters for later")
	QuestManager.accept_quest("atalake_investigation")
	GameManager.set_flag("quest_atalake_investigation_phase", 1)
	murder = _find(Departures.Group.STORY, "atalake_investigation")
	assert_eq(murder.state, Departures.State.ACTIVE)
	assert_eq(murder.place.id, "collapsed_tenement")
	GameManager.set_flag("quest_atalake_investigation_completed", true)
	murder = _find(Departures.Group.STORY, "atalake_investigation")
	assert_eq(murder.state, Departures.State.DONE)
	assert_false(Departures.can_set_out(murder), "a finished story is not replayed")


func test_quest_without_a_dungeon_has_nowhere_to_go() -> void:
	var errand: Departures.Departure = _find(Departures.Group.STORY, "doctors_supplies")
	assert_null(errand.place)
	assert_false(Departures.can_set_out(errand))


func test_preparing_a_contract_accepts_it_and_ties_the_run_to_it() -> void:
	var data: Dictionary = Departures.prepare(_find(Departures.Group.CONTRACTS, "bandit_toll"))
	assert_true(QuestManager.is_quest_active("bandit_toll"))
	assert_eq(data["quest_id"], "bandit_toll")
	assert_true(str(data["dungeon_id"]).begins_with("bandit_toll_"))
	assert_not_null(DungeonManager.get_dungeon_data(data["dungeon_id"]), "the generated dungeon is registered")
	var contract: Departures.Departure = _find(Departures.Group.CONTRACTS, "bandit_toll")
	assert_eq(contract.goals[0], "Kill 4 bandits terrorizing the old mine (0 / 4)")
	assert_eq(Departures.list_group(Departures.Group.CONTRACTS)[0].id, "bandit_toll", "in progress first")


func test_preparing_an_authored_quest_uses_its_dungeon() -> void:
	var data: Dictionary = Departures.prepare(_find(Departures.Group.STORY, "atalake_investigation"))
	assert_eq(data["dungeon_id"], "atalake_manor")


func test_quest_is_not_accepted_when_its_dungeon_cannot_be_built() -> void:
	var broken: Departures.Departure = _find(Departures.Group.CONTRACTS, "bandit_toll")
	broken.dungeon_id = "no_such_place"
	assert_eq(Departures.prepare(broken), {})
	assert_false(QuestManager.is_quest_active("bandit_toll"))
