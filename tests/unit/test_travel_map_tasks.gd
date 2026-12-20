extends GutTest
## Unit tests for the Travel Map's synthesized task pins — accepted repeatable
## tasks appear as map locations (no auto-teleport from the Guild Board; the
## player travels to dungeons through the map).

const TravelMap = preload("res://scenes/hub/travel_map.gd")


func _make_quest(id: String, repeatable: bool, template: String) -> QuestData:
	var quest := QuestData.new()
	quest.id = id
	quest.display_name = id.capitalize()
	quest.is_repeatable = repeatable
	quest.dungeon_template = template
	return quest


func test_task_pins_only_for_repeatable_template_quests() -> void:
	var quests: Array = [
		_make_quest("story_quest", false, ""),
		_make_quest("clean_basement", true, "basement"),
		_make_quest("templateless_task", true, ""),
	]
	var locs: Array = TravelMap.build_task_locations(quests)
	assert_eq(locs.size(), 1, "only repeatable quests with a template get pins")
	var loc: Resource = locs[0]
	assert_eq(loc.id, "task_clean_basement")
	assert_eq(loc.dungeon_id, "basement")
	assert_eq(loc.activating_quest_id, "clean_basement",
		"pin must activate/deactivate with its quest")


func test_task_pin_position_comes_from_template_table() -> void:
	var locs: Array = TravelMap.build_task_locations([_make_quest("t", true, "forest")])
	assert_eq(locs[0].map_position, TravelMap.TEMPLATE_PIN_POS["forest"])


func test_unknown_template_gets_default_position() -> void:
	var locs: Array = TravelMap.build_task_locations([_make_quest("t", true, "swamp")])
	assert_eq(locs[0].map_position, Vector2(0.45, 0.50))


func test_empty_quest_list_yields_no_pins() -> void:
	assert_eq(TravelMap.build_task_locations([]).size(), 0)
