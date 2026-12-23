extends GutTest
## The departure table screen: groups, selection, setting out once, coming back.

const TableScene := preload("res://scenes/hub/departure/departure_table.tscn")
const _Brief := preload("res://scenes/hub/departure/departure_brief.gd")

var _table: Control


func before_each() -> void:
	while TutorialManager.is_showing():  # left by the test of another scene
		TutorialManager._dismiss()
	get_tree().paused = false
	GameManager.new_game()
	GameManager.set_flag("tutorial_first_quest", true)
	SceneManager.clear_stack()
	_table = _open()


func after_each() -> void:
	SceneManager._pending_request = {}
	SceneManager._is_transitioning = false


func _open() -> Control:
	var table: Control = TableScene.instantiate()
	add_child_autofree(table)
	return table


func _row_of(id: String) -> int:
	for i in range(_table._rows.size()):
		if _table._rows[i].departure.id == id:
			return i
	return -1


func _press(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	_table._unhandled_input(event)


func test_opens_on_the_next_mission_to_do() -> void:
	assert_eq(_table._get_selected_id(), "mission_easy_01")
	GameManager.mark_mission_complete("mission_easy_01")
	assert_eq(_open()._get_selected_id(), "mission_medium_01")


func test_opens_on_the_story_once_the_missions_are_done() -> void:
	for id in ["mission_easy_01", "mission_medium_01", "mission_hard_01"]:
		GameManager.mark_mission_complete(id)
	assert_eq(_open()._group, Departures.Group.STORY)


func test_the_road_goes_out_when_the_next_line_has_no_place() -> void:
	_table.open_group(Departures.Group.STORY, "atalake_investigation")
	await wait_seconds(0.15)
	_table._select(_row_of("doctors_supplies"))
	await wait_seconds(0.7)
	assert_eq(_table._stage._trail.multimesh.visible_instance_count, 0)


func test_a_quest_accepted_with_nowhere_to_go_is_not_proposed_first() -> void:
	for id in ["mission_easy_01", "mission_medium_01", "mission_hard_01"]:
		GameManager.mark_mission_complete(id)
	var story: Array[Departures.Departure] = Departures.list_group(Departures.Group.STORY)
	for departure in story:
		if departure.id == "atalake_investigation":
			GameManager.set_flag("quest_atalake_investigation_accepted", true)
			GameManager.set_flag("quest_atalake_investigation_completed", true)
		else:
			QuestManager.accept_quest(departure.id)
	assert_eq(_open()._group, Departures.Group.CONTRACTS)


func test_a_long_brief_stays_above_the_action() -> void:
	var departure: Departures.Departure = _table._get_selected()
	departure.text = "A very long tale. ".repeat(120)
	_table._brief.show_departure(departure)
	await wait_seconds(0.2)
	var brief: Control = _table._brief
	assert_lt(brief.position.y + brief.get_combined_minimum_size().y * brief.scale.y,
		_table._action.position.y)


func test_a_double_click_on_a_line_sets_out() -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	_table._rows[0]._gui_input(click)
	assert_false(_table._leaving)
	click.double_click = true
	_table._rows[0]._gui_input(click)
	assert_true(_table._leaving)


func test_keys_choose_a_line_and_a_group() -> void:
	_press(KEY_DOWN)
	assert_eq(_table._get_selected_id(), "mission_medium_01")
	assert_true(_table._action.disabled, "locked")
	_press(KEY_E)
	assert_eq(_table._group, Departures.Group.STORY)
	_press(KEY_Q)
	_press(KEY_Q)
	assert_eq(_table._group, Departures.Group.CONTRACTS, "the groups go round")
	_press(KEY_UP)
	assert_eq(_table._selected, _table._rows.size() - 1)


func test_locked_mission_does_not_start() -> void:
	_table._select(2)
	_press(KEY_ENTER)
	assert_false(_table._leaving)
	assert_eq(_table._action.text, "Locked")


func test_name_on_the_map_selects_the_line() -> void:
	_table.open_group(Departures.Group.CONTRACTS)
	for tag in _table._tags:
		if _table._tags[tag].id == "old_ruins":
			tag.pressed.emit()
	assert_eq(_table._get_selected_id(), "salvage_run")


func test_two_departures_share_one_name_on_the_map() -> void:
	_table._make_tags([_table._rows[0].departure, _table._rows[0].departure] as Array[Departures.Departure])
	assert_eq(_table._tags.size(), 1)


func test_setting_out_enters_the_dungeon_once() -> void:
	SceneManager._is_transitioning = false
	_table.set_out()
	assert_true(_table._leaving)
	_table.set_out()
	_press(KEY_ESCAPE)
	_table._select(1)
	_table.open_group(Departures.Group.STORY)
	assert_eq(_table._get_selected_id(), "mission_easy_01", "nothing moves once the party left")
	SceneManager._is_transitioning = true  # hold the push
	await get_tree().create_timer(0.9).timeout
	var request: Dictionary = SceneManager._pending_request
	assert_eq(request.get("type"), "push")
	assert_eq(request.get("path"), MissionLauncher.DUNGEON_WORLD_SCENE)
	assert_eq(request.get("data", {}).get("mission_id"), "mission_easy_01")


func test_back_from_the_dungeon_shows_what_was_done() -> void:
	_table.set_out()
	GameManager.mark_mission_complete("mission_easy_01")
	_table.receive_data({})
	SceneManager._is_transitioning = true  # hold the push of the first departure
	assert_eq(_table._get_selected_id(), "mission_medium_01")
	assert_false(_table._action.disabled)
	assert_eq(_table._rows[0].departure.state, Departures.State.DONE)
	await get_tree().create_timer(0.9).timeout


func test_errand_is_accepted_without_travelling() -> void:
	_table.open_group(Departures.Group.STORY, "doctors_supplies")
	assert_eq(_table._action.text, "Accept")
	_table._action.pressed.emit()
	assert_true(QuestManager.is_quest_active("doctors_supplies"))
	assert_false(_table._leaving)
	assert_eq(_table._get_selected_id(), "doctors_supplies")
	assert_false(_table._action.visible, "nothing left to press")


func test_brief_counts_the_enemies_of_the_boss_fight() -> void:
	assert_eq(_Brief.format_enemies(_table._rows[0].departure.enemies), "Timber Wolf ×2")
	assert_eq(_Brief.format_enemies([] as Array[EnemyData]), "Unknown")
