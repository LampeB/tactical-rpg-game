extends GutTest
## Scripted E2E "playthrough" test — the Selenium/Cypress equivalent for this
## game. Unlike every other integration test in this suite (which instantiate
## ONE scene directly), this drives the REAL scene chain a player takes:
## Hub -> Guild Board -> accept quest -> Hub -> Travel Map -> pin -> dungeon.
## Every "click" fires the actual signal a mouse click would (Button.pressed,
## or a synthesized InputEventMouseButton through Control.gui_input for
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

## Depth-first search for a Button with exact visible text — the Godot
## equivalent of Selenium's find_element(By.XPATH, "//button[text()='...']").
func _find_button_by_text(root: Node, text: String) -> Button:
	if root is Button and (root as Button).text == text:
		return root
	for i in range(root.get_child_count()):
		var found: Button = _find_button_by_text(root.get_child(i), text)
		if found:
			return found
	return null


## Depth-first search for a Control tagged via set_meta(key, value) — mirrors
## how guild_board.gd tags each quest row with set_meta("quest_id", ...),
## the closest thing this codebase has to a data-testid attribute.
func _find_by_meta(root: Node, key: String, value: Variant) -> Control:
	if root is Control and root.has_meta(key) and root.get_meta(key) == value:
		return root
	for i in range(root.get_child_count()):
		var found: Control = _find_by_meta(root.get_child(i), key, value)
		if found:
			return found
	return null


## Synthesizes a real left-click InputEventMouseButton through gui_input —
## for code-built rows (PanelContainer) that aren't Button nodes and so have
## no .pressed signal, only a raw gui_input handler.
func _click_via_gui_input(control: Control) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	control.gui_input.emit(event)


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
	# --- Hub -> Guild Board ---
	_hub._guild_board_button.pressed.emit()
	await _wait_for_scene_manager()
	var guild_board: Node = get_tree().current_scene
	assert_ne(guild_board, _hub, "Guild Board must have replaced Hub as current_scene")

	# --- Select "The Atalake Murder" by its quest_id locator, then Accept ---
	var quest_row: Control = _find_by_meta(guild_board, "quest_id", "atalake_investigation")
	assert_not_null(quest_row, "Atalake quest row must be present in the Quests section")
	_click_via_gui_input(quest_row)
	await get_tree().process_frame

	var accept_btn: Button = _find_button_by_text(guild_board, "Accept Quest")
	assert_not_null(accept_btn, "Accept Quest button must appear once a quest row is selected")
	assert_false(QuestManager.is_quest_active("atalake_investigation"))
	accept_btn.pressed.emit()
	assert_true(QuestManager.is_quest_active("atalake_investigation"),
		"accepting via the real button must activate the quest")

	# Accepting the FIRST-EVER quest on a fresh save triggers TutorialManager's
	# "first_quest" popup, which pauses the tree (get_tree().paused = true)
	# until dismissed — exactly as a real player would see it. Undismissed,
	# it silently stalls every Tween-based scene transition from here on
	# (found by this very test hanging indefinitely on the next pop_scene).
	# A real player dismisses it with any click/Space/Enter/Escape.
	if TutorialManager._is_showing:
		TutorialManager._dismiss()
	assert_false(get_tree().paused, "the tutorial popup must be dismissed before continuing")

	# --- Guild Board -> back to Hub -> Travel Map ---
	var back_btn: Button = _find_button_by_text(guild_board, "< Back")
	assert_not_null(back_btn)
	back_btn.pressed.emit()
	await _wait_for_scene_manager()
	assert_eq(get_tree().current_scene, _hub, "popping Guild Board must restore the SAME Hub instance")

	_hub._map_button.pressed.emit()
	await _wait_for_scene_manager()
	var travel_map: Node = get_tree().current_scene
	await get_tree().process_frame  # travel_map's own _refresh_pins awaits one frame for canvas size

	# --- Click the Atalake pin, confirm Travel ---
	var pin: Button = travel_map._pin_buttons.get("atalake_manor_pin")
	assert_not_null(pin, "Atalake's map pin must exist")
	assert_false(pin.disabled, "pin must be enabled now that the quest is active")
	pin.pressed.emit()
	await get_tree().process_frame

	var travel_btn: Button = _find_button_by_text(travel_map, "Travel")
	assert_not_null(travel_btn, "confirm modal's Travel button must be reachable")
	travel_btn.pressed.emit()
	await _wait_for_scene_manager()

	# --- Real dungeon, real data, real sealed-room behaviour ---
	var dw: Node = get_tree().current_scene
	assert_eq(dw._dungeon_id, "atalake_manor",
		"clicking the pin and confirming Travel must load the real authored dungeon")
	assert_true(dw._secret_rooms.has("room_east_wing"))

	var room_node = dw._room_nodes["room_east_wing"]
	assert_gt(room_node._door_barriers.size(), 0,
		"East Wing must be sealed at the start of a fresh playthrough")

	GameManager.set_flag("atalake_p2_complete", true)
	assert_eq(room_node._door_barriers.size(), 0,
		"the SAME sealed-room mechanism must open live once the story flag the player would " +
		"earn by finishing Part I is set — proves the whole chain end to end")
