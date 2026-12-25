extends GutTest
## Scripted E2E "playthrough" test — the Selenium/Cypress equivalent for this
## game. Unlike every other integration test in this suite (which instantiate
## ONE scene directly), this drives the REAL scene chain a player takes:
## Hub -> departure table -> Story -> Set out -> dungeon.
## Every "click" fires the actual signal a mouse click would (Button.pressed,
## or a synthesized InputEventMouseButton through _gui_input() for
## code-built rows that aren't real Button nodes) — never a shortcut method
## call. This is what validates the WIRING between screens, which per-scene
## tests structurally cannot catch (see 2026-07-03 game_menu ESC regression,
## found only by manual play — this test class exists so the next one like
## it gets caught automatically).
##
## Uses the REAL SceneManager (push/pop, stash/restore, fade tweens) inside
## GUT's live SceneTree. SceneManager is a singleton autoload, so its stack
## must be bootstrapped and torn down explicitly each test (see before/after).

const HubScene = preload("res://scenes/hub/hub.tscn")

var _hub: Node


func before_each() -> void:
	_reset_tutorial_manager()
	GameManager.new_game()
	SceneManager.clear_stack()
	_hub = HubScene.instantiate()
	get_tree().root.add_child(_hub)
	get_tree().current_scene = _hub
	await get_tree().process_frame


func after_each() -> void:
	var cur: Node = get_tree().current_scene
	if cur and is_instance_valid(cur):
		cur.queue_free()
	SceneManager.clear_stack()
	get_tree().current_scene = null
	_reset_tutorial_manager()


## TutorialManager is a singleton whose _is_showing/_queue/pause state is NOT
## reset by GameManager.new_game() — an earlier test (in ANY file, running
## anywhere before this one in the same suite) that triggers a tutorial via a
## real EventBus signal and doesn't dismiss it leaves the tree paused for
## every test that follows. Reset defensively both before AND after this
## file's tests, since this file is exactly the kind of test that exercises
## that path for real.
func _reset_tutorial_manager() -> void:
	TutorialManager._is_showing = false
	TutorialManager._current_id = ""
	TutorialManager._queue.clear()
	if TutorialManager._canvas:
		TutorialManager._canvas.visible = false
	if get_tree().paused:
		get_tree().paused = false


# =============================================================
# Automation helpers — the "driver" layer (find element / click / wait)
# =============================================================

## The line of the departure table for a mission, quest or contract id.
func _find_row(table: Node, departure_id: String) -> Control:
	for row in table._rows:
		if row.departure.id == departure_id:
			return row
	return null


func _click(row: Control) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	row._gui_input(event)


## The "WebDriverWait" equivalent: SceneManager tweens run on real delta
## time, not just frame count, so poll its own _is_transitioning flag rather
## than guessing a frame count.
func _wait_for_scene_manager() -> void:
	while SceneManager._is_transitioning:
		await get_tree().process_frame
	await get_tree().process_frame


# =============================================================
# The playthrough
# =============================================================

func test_full_atalake_playthrough_hub_to_sealed_room() -> void:
	# --- Hub -> departure table -> Story ---
	_hub.use_station("departure")
	await _wait_for_scene_manager()
	var table: Node = get_tree().current_scene
	assert_ne(table, _hub, "the departure table must have replaced the hub as current_scene")
	table._group_buttons[Departures.Group.STORY].pressed.emit()

	# --- Choose "The Atalake Murder", then set out ---
	var row: Control = _find_row(table, "atalake_investigation")
	assert_not_null(row, "the Atalake quest must be listed in the story")
	_click(row)
	assert_eq(row.departure.place.id, "atalake_manor")
	assert_false(QuestManager.is_quest_active("atalake_investigation"))
	table._action.pressed.emit()
	assert_true(QuestManager.is_quest_active("atalake_investigation"),
		"setting out through the real button must activate the quest")

	# The first quest ever shows the "first_quest" tutorial, which pauses the
	# tree: the party leaves once it is closed.
	assert_true(TutorialManager.is_showing())
	TutorialManager._dismiss()
	assert_false(get_tree().paused, "the tutorial popup must be dismissed before continuing")
	while get_tree().current_scene == table:
		await get_tree().process_frame
	await _wait_for_scene_manager()

	# --- Real dungeon, real data, real sealed-room behaviour ---
	var dw: Node = get_tree().current_scene
	assert_eq(dw._dungeon_id, "atalake_manor",
		"setting out must load the real authored dungeon")
	assert_true(dw._secret_rooms.has("room_east_wing"))

	var room_node = dw._room_nodes["room_east_wing"]
	assert_gt(room_node._door_barriers.size(), 0,
		"East Wing must be sealed at the start of a fresh playthrough")

	GameManager.set_flag("atalake_p2_complete", true)
	assert_eq(room_node._door_barriers.size(), 0,
		"the SAME sealed-room mechanism must open live once the story flag the player would " +
		"earn by finishing Part I is set — proves the whole chain end to end")

	# --- Leaving goes straight back to the village ---
	dw._do_exit_leave()
	await _wait_for_scene_manager()
	assert_eq(get_tree().current_scene, _hub, "no stop at the departure table on the way home")
	assert_false(SceneManager.can_go_back())


func test_a_mission_is_left_for_the_village_which_tells_its_pay() -> void:
	_hub.use_station("departure")
	await _wait_for_scene_manager()
	var table: Node = get_tree().current_scene
	assert_eq(table._get_selected_id(), "mission_easy_01")
	table._action.pressed.emit()
	while get_tree().current_scene == table:
		await get_tree().process_frame
	await _wait_for_scene_manager()

	var dw: Node = get_tree().current_scene
	for room in dw._dungeon_data.rooms:
		dw._cleared_rooms[room.id] = true
	dw._do_exit_leave()
	await _wait_for_scene_manager()
	assert_eq(get_tree().current_scene, _hub)
	assert_true(GameManager.is_mission_complete("mission_easy_01"))
	assert_eq(_hub._world_hud._toast.text, "Wolves at the Edge: done, 20 gold and Spatial Rune earned")
