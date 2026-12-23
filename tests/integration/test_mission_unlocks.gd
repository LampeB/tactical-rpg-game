extends GutTest
## Mission unlock conditions: required missions and story-flag gates
## (docs/hub-and-missions.md, "Unlock conditions").

const _UnlockCondition = preload("res://scripts/resources/dungeon/unlock_condition.gd")

var _saved_completed: Array[String] = []
var _saved_flags: Dictionary = {}


func before_each() -> void:
	_saved_completed = GameManager.completed_missions.duplicate()
	_saved_flags = GameManager.story_flags.duplicate()
	GameManager.completed_missions.clear()


func after_each() -> void:
	GameManager.completed_missions.clear()
	for i in range(_saved_completed.size()):
		GameManager.completed_missions.append(_saved_completed[i])
	GameManager.story_flags = _saved_flags


func _mission(id: String, required: Array[String] = []) -> MissionData:
	var m := MissionData.new()
	m.id = id
	m.display_name = id.capitalize()
	m.required_missions = required
	return m


func test_mission_without_requirements_is_unlocked() -> void:
	assert_true(MissionDatabase.is_unlocked(_mission("free")))


func test_required_mission_locks_until_completed() -> void:
	var m: MissionData = _mission("second", ["mission_easy_01"] as Array[String])
	assert_false(MissionDatabase.is_unlocked(m))
	var easy: MissionData = MissionDatabase.get_mission("mission_easy_01")
	assert_eq(MissionDatabase.get_lock_reason(m), "Complete first: %s" % easy.display_name)
	GameManager.mark_mission_complete("mission_easy_01")
	assert_true(MissionDatabase.is_unlocked(m))
	assert_eq(MissionDatabase.get_lock_reason(m), "")


func test_completed_mission_stays_unlocked() -> void:
	# Older saves could finish a later mission first: it stays replayable.
	var hard: MissionData = MissionDatabase.get_mission("mission_hard_01")
	GameManager.mark_mission_complete("mission_hard_01")
	assert_true(MissionDatabase.is_unlocked(hard))


func test_unknown_required_mission_shows_its_id() -> void:
	var m: MissionData = _mission("x", ["no_such_mission"] as Array[String])
	assert_eq(MissionDatabase.get_missing_requirements(m), ["no_such_mission"] as Array[String])


func test_story_flag_condition_gates_the_mission() -> void:
	var m: MissionData = _mission("flagged")
	var cond := _UnlockCondition.new()
	cond.condition_type = Enums.ConditionType.STORY_FLAG
	cond.story_flag_key = "test_mission_gate"
	m.unlock_conditions = [cond] as Array[UnlockCondition]
	GameManager.story_flags.erase("test_mission_gate")
	assert_false(MissionDatabase.is_unlocked(m))
	assert_eq(MissionDatabase.get_lock_reason(m), "Not available yet")
	GameManager.story_flags["test_mission_gate"] = "true"
	assert_true(MissionDatabase.is_unlocked(m))


func test_shipped_missions_unlock_in_a_chain() -> void:
	var easy: MissionData = MissionDatabase.get_mission("mission_easy_01")
	var medium: MissionData = MissionDatabase.get_mission("mission_medium_01")
	var hard: MissionData = MissionDatabase.get_mission("mission_hard_01")
	assert_true(MissionDatabase.is_unlocked(easy))
	assert_false(MissionDatabase.is_unlocked(medium))
	assert_false(MissionDatabase.is_unlocked(hard))
	GameManager.mark_mission_complete("mission_easy_01")
	assert_true(MissionDatabase.is_unlocked(medium))
	assert_false(MissionDatabase.is_unlocked(hard))
	GameManager.mark_mission_complete("mission_medium_01")
	assert_true(MissionDatabase.is_unlocked(hard))


func test_get_available_skips_locked_and_completed() -> void:
	var ids: Array[String] = []
	var available: Array = MissionDatabase.get_available(GameManager.completed_missions)
	for i in range(available.size()):
		ids.append(available[i].id)
	assert_true(ids.has("mission_easy_01"))
	assert_false(ids.has("mission_medium_01"))
	GameManager.mark_mission_complete("mission_easy_01")
	ids.clear()
	available = MissionDatabase.get_available(GameManager.completed_missions)
	for i in range(available.size()):
		ids.append(available[i].id)
	assert_false(ids.has("mission_easy_01"))
	assert_true(ids.has("mission_medium_01"))


func _open_board() -> Control:
	var board: Control = load("res://scenes/hub/mission_board.tscn").instantiate()
	add_child_autofree(board)
	return board


func test_board_disables_locked_missions() -> void:
	var board: Control = _open_board()
	assert_false(board._cards["mission_easy_01"].disabled)
	assert_true(board._cards["mission_medium_01"].disabled)
	assert_true(board._cards["mission_hard_01"].disabled)


func test_board_opens_on_the_next_mission_to_do() -> void:
	assert_eq(_open_board()._selected.id, "mission_easy_01")
	GameManager.mark_mission_complete("mission_easy_01")
	assert_eq(_open_board()._selected.id, "mission_medium_01")


func test_board_refreshes_after_a_mission_is_done() -> void:
	var board: Control = _open_board()
	board._start_button.disabled = true  # as when the dungeon was entered
	GameManager.mark_mission_complete("mission_easy_01")
	board.receive_data({})
	assert_false(board._cards["mission_medium_01"].disabled)
	assert_eq(board._selected.id, "mission_medium_01")
	assert_false(board._start_button.disabled)


func test_board_start_is_disabled_for_a_locked_mission() -> void:
	var board: Control = _open_board()
	assert_false(board._start_button.disabled)
	board.select_mission(MissionDatabase.get_mission("mission_hard_01"))
	assert_true(board._start_button.disabled)


func test_board_lists_the_boss_enemies_with_their_count() -> void:
	var board: Control = _open_board()
	var enemies: Array[EnemyData] = board._get_boss_enemies(MissionDatabase.get_mission("mission_easy_01"))
	assert_eq(board._format_roster(enemies), "Timber Wolf ×2")


func test_board_start_enters_the_dungeon_of_the_mission_once() -> void:
	var board: Control = _open_board()
	SceneManager._is_transitioning = true  # hold the push
	board._start_button.pressed.emit()
	GameManager.completed_missions.append("mission_easy_01")
	board._refresh()
	board._start_button.pressed.emit()  # another mission chosen during the fade
	board._on_back_pressed()  # Esc during the fade
	var request: Dictionary = SceneManager._pending_request
	SceneManager._pending_request = {}
	SceneManager._is_transitioning = false
	assert_eq(request.get("type"), "push")
	assert_eq(request.get("path"), MissionLauncher.DUNGEON_WORLD_SCENE)
	assert_eq(request.get("data", {}).get("mission_id"), "mission_easy_01")
	assert_true(board._start_button.disabled)
	board.receive_data({})
	assert_false(board._start_button.disabled)
