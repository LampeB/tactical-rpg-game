extends GutTest
## Scripted E2E playthrough for the 3 new procedural side missions — same
## methodology as test_playthrough_atalake.gd (real Hub -> Guild Board ->
## Travel Map -> dungeon navigation, real signals, no shortcut method calls).
##
## Every objective is driven through the REAL dispatch chain a player's
## actions go through: real room-entry detection, real event firing, real
## combat start/force-win, real NPC-panel interaction, real dialogue push.
## This is deliberately NOT the same as the first draft of this file, which
## called GameManager.add_quest_item()/EventBus.combat_ended.emit() directly
## and passed while the real Salvage Run collect quest was silently broken
## in actual play (data/items/materials/ was never scanned by ItemDatabase —
## see item_database.gd ITEM_DIRS). Driving navigation AND event dispatch for
## real is what catches that class of bug; only the innermost UI mechanics
## (combat's own turn resolution, dialogue's own line-by-line UI) are still
## driven via their proven force-outcome patterns, since those have their
## own dedicated coverage elsewhere.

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


## See the identical helper + comment in test_playthrough_atalake.gd —
## TutorialManager's _is_showing/_queue/pause state is a process-wide
## singleton that GameManager.new_game() does not reset.
func _reset_tutorial_manager() -> void:
	TutorialManager._is_showing = false
	TutorialManager._current_id = ""
	TutorialManager._queue.clear()
	if TutorialManager._canvas:
		TutorialManager._canvas.visible = false
	if get_tree().paused:
		get_tree().paused = false


# =============================================================
# Automation helpers (identical to test_playthrough_atalake.gd)
# =============================================================

func _find_button_by_text(root: Node, text: String) -> Button:
	if root is Button and (root as Button).text == text:
		return root
	for i in range(root.get_child_count()):
		var found: Button = _find_button_by_text(root.get_child(i), text)
		if found:
			return found
	return null


func _find_by_meta(root: Node, key: String, value: Variant) -> Control:
	if root is Control and root.has_meta(key) and root.get_meta(key) == value:
		return root
	for i in range(root.get_child_count()):
		var found: Control = _find_by_meta(root.get_child(i), key, value)
		if found:
			return found
	return null


func _click_via_gui_input(control: Control) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	control.gui_input.emit(event)


func _wait_for_scene_manager() -> void:
	while SceneManager._is_transitioning:
		if TutorialManager._is_showing:
			TutorialManager._dismiss()
		await get_tree().process_frame
	await get_tree().process_frame


## Real Hub -> Guild Board -> accept -> dismiss first-quest tutorial if shown
## -> back to Hub -> Travel Map -> click the auto-synthesized Task pin ->
## confirm Travel. Returns the real dungeon_world instance now current_scene.
func _accept_task_and_travel(quest_id: String) -> Node:
	_hub._guild_board_button.pressed.emit()
	await _wait_for_scene_manager()
	var guild_board: Node = get_tree().current_scene

	var quest_row: Control = _find_by_meta(guild_board, "quest_id", quest_id)
	assert_not_null(quest_row, "'%s' must be listed on the Guild Board" % quest_id)
	_click_via_gui_input(quest_row)
	await get_tree().process_frame

	var accept_btn: Button = _find_button_by_text(guild_board, "Accept Task")
	assert_not_null(accept_btn, "repeatable quests show 'Accept Task' (not 'Accept Quest')")
	accept_btn.pressed.emit()
	assert_true(QuestManager.is_quest_active(quest_id))

	if TutorialManager._is_showing:
		TutorialManager._dismiss()

	var back_btn: Button = _find_button_by_text(guild_board, "< Back")
	back_btn.pressed.emit()
	await _wait_for_scene_manager()

	_hub._map_button.pressed.emit()
	await _wait_for_scene_manager()
	var travel_map: Node = get_tree().current_scene
	await get_tree().process_frame  # travel_map's _refresh_pins awaits a frame for canvas size

	var pin: Button = travel_map._pin_buttons.get("task_%s" % quest_id)
	assert_not_null(pin, "accepting a repeatable task must synthesize its Travel Map pin")
	assert_false(pin.disabled)
	pin.pressed.emit()
	await get_tree().process_frame

	var travel_btn: Button = _find_button_by_text(travel_map, "Travel")
	assert_not_null(travel_btn)
	travel_btn.pressed.emit()
	await _wait_for_scene_manager()

	return get_tree().current_scene


## Walks the real player to a room's centre and runs the SAME entry-detection
## the game's own _process loop calls every frame — auto-triggering EVENT/
## COMBAT/BOSS rooms exactly like a real footstep would, through the real
## dispatch chain (not a shortcut call to the deep-mechanic function).
## Dismisses any resulting info panel (e.g. an EVENT room's "You found X")
## like a real Continue click — _check_room_entry() silently no-ops while a
## panel is open (dw._room_panel != null), exactly like it must for a real
## player, so leaving it open would (and once did, during this file's own
## development) silently swallow every room walked into after the first.
func _walk_into_room(dw: Node, room_id: String) -> void:
	dw._player.position = dw._room_world_pos(room_id)
	dw._check_room_entry()
	if dw._room_panel and is_instance_valid(dw._room_panel):
		dw._room_panel.closed.emit("leave", null)


## World position of one local cell inside a room's footprint — mirrors
## room_cell_at()'s forward math for walking into embedded combat cells.
func _cell_world_pos(rd: RoomData, cell: Vector2i) -> Vector3:
	return Vector3((rd.grid_position.x + cell.x) * 24.0, 0.0, (rd.grid_position.y + cell.y) * 24.0)


## Waits for a just-started real combat's async bridge to spin up, force-
## kills every real enemy CombatEntity (the same proven pattern
## test_dungeon_combat_bridge.gd's _force_victory uses), waits for the real
## victory delay to resolve, then pops the real loot screen the way "Take
## All"/Continue would — leaving dw walkable again for the next room.
## TutorialManager shows "Combat Basics" on the FIRST real EventBus.combat_started
## (see tutorial_manager.gd _on_combat_started) and pauses the tree via
## get_tree().paused = true. SceneManager's fade Tweens run on the default
## PROCESS_MODE_INHERIT, so they silently stop advancing while paused — an
## undismissed tutorial here doesn't just miss an assertion, it permanently
## hangs the very next SceneManager.push_scene() (the post-victory loot
## screen), since `await tween.finished` never fires while paused. Exactly
## which frame the tutorial pops on isn't guaranteed (it depends on when the
## combat manager finishes starting), so this must be polled alongside every
## wait in _win_current_combat, not just checked once. A real player
## dismisses this by clicking/pressing a key; drive the same real _dismiss()
## the tutorial's own input handler calls.
func _dismiss_combat_tutorial_if_shown() -> void:
	if TutorialManager._is_showing:
		TutorialManager._dismiss()


func _win_current_combat(dw: Node) -> void:
	var frames: int = 0
	while not dw._combat_bridge and frames < 60:
		await get_tree().process_frame
		_dismiss_combat_tutorial_if_shown()
		frames += 1
	assert_not_null(dw._combat_bridge, "entering a combat room/cell must start real combat")
	_dismiss_combat_tutorial_if_shown()

	frames = 0
	while (not dw._combat_bridge._orchestrator or not dw._combat_bridge._orchestrator._combat_manager) and frames < 90:
		await get_tree().process_frame
		_dismiss_combat_tutorial_if_shown()
		frames += 1
	var cm: CombatManager = dw._combat_bridge._orchestrator._combat_manager
	assert_not_null(cm, "combat manager must exist once the bridge finishes starting")
	_dismiss_combat_tutorial_if_shown()

	var enemies: Array = cm.enemy_entities
	for i in range(enemies.size()):
		enemies[i].current_hp = 0
		enemies[i].is_dead    = true
	cm._check_combat_end()
	_dismiss_combat_tutorial_if_shown()

	frames = 0
	while dw._combat_bridge and frames < 240:
		await get_tree().process_frame
		_dismiss_combat_tutorial_if_shown()
		frames += 1
	assert_null(dw._combat_bridge, "combat must resolve back to null bridge within the timeout")
	_dismiss_combat_tutorial_if_shown()

	# _on_combat_ended nulls _combat_bridge and calls SceneManager.push_scene()
	# for the loot screen in the same synchronous call (dungeon_world.gd) —
	# SceneManager._is_transitioning flips true immediately, but current_scene
	# itself isn't swapped until AFTER an async fade-out tween finishes. Polling
	# only "bridge == null" can land in that in-between window, where
	# current_scene still reads as dw even though the loot push is already
	# under way — comparing current_scene right away is a race that can skip
	# the pop entirely and leave the push's own transition running unawaited
	# into the next test (confirmed cause of a cross-test hang: the orphaned
	# coroutine later grabbed whatever scene was current at that point, which
	# by then belonged to a different test). Wait for the transition to either
	# start or fully settle before reading current_scene.
	var settle_frames: int = 0
	while not SceneManager._is_transitioning and get_tree().current_scene == dw and settle_frames < 60:
		await get_tree().process_frame
		settle_frames += 1
	await _wait_for_scene_manager()

	if get_tree().current_scene != dw:
		SceneManager.pop_scene()
		await _wait_for_scene_manager()


## Walks into and wins every real combat threat in the generated dungeon —
## both guaranteed spine COMBAT rooms AND any embedded combat cell inside a
## large room (salvage_run.tres rolls those independently via
## large_room_chance, so a test that only handles spine COMBAT rooms is
## flaky against unseeded generation: it happened to miss one during this
## file's own development, which is exactly the class of gap a thorough
## player exploring the whole dungeon would not leave behind).
func _clear_all_combat(dw: Node) -> void:
	for i in range(dw._dungeon_data.rooms.size()):
		var rd: RoomData = dw._dungeon_data.rooms[i]
		if rd.room_type == Enums.RoomType.COMBAT:
			_walk_into_room(dw, rd.id)
			await _win_current_combat(dw)
		for c in range(rd.combat_cells.size()):
			var cc: DungeonCombatCellData = rd.combat_cells[c]
			if cc.encounter_id.is_empty():
				continue
			dw._player.position = _cell_world_pos(rd, cc.cell)
			dw._check_room_entry()
			await _win_current_combat(dw)


# =============================================================
# Bandit Toll — KILL (specific enemy, count-based)
# =============================================================

func test_bandit_toll_playthrough_generates_matching_dungeon_and_completes() -> void:
	var dw: Node = await _accept_task_and_travel("bandit_toll")
	assert_true(dw._dungeon_id.begins_with("bandit_toll_"),
		"the generated run id must be scoped to this quest (see the KILL_ALL cross-contamination fix)")
	assert_eq(dw._dungeon_data.dungeon_type, Enums.DungeonType.MINE)

	var bandit_combats: int = 0
	for i in range(dw._dungeon_data.rooms.size()):
		var rd: RoomData = dw._dungeon_data.rooms[i]
		if rd.room_type == Enums.RoomType.COMBAT and rd.encounter_id == "encounter_bandits":
			bandit_combats += 1
	assert_eq(bandit_combats, 2, "bandit_toll.tres guarantees 2 bandit combat rooms (2 bandits each = 4 kills)")

	# bandit_toll is repeatable: complete_quest() resets its accepted/completed
	# flags back to false IMMEDIATELY on completion — is_quest_completed()
	# after the fact checks transient state. Watch the durable signal instead.
	watch_signals(EventBus)
	await _clear_all_combat(dw)
	assert_signal_emitted_with_parameters(EventBus, "quest_completed", ["bandit_toll"],
		"winning 2 real bandit fights (4 real kills) must complete the quest end to end")


# =============================================================
# The Hermit's Warning — TALK_TO (guaranteed NPC placement)
# =============================================================

func test_hermit_warning_playthrough_hermit_is_reachable_and_completes() -> void:
	var dw: Node = await _accept_task_and_travel("hermit_warning")
	assert_true(dw._dungeon_id.begins_with("hermit_warning_"))
	assert_eq(dw._dungeon_data.dungeon_type, Enums.DungeonType.SEWER)

	var hermit_room: RoomData = null
	for i in range(dw._dungeon_data.rooms.size()):
		var rd: RoomData = dw._dungeon_data.rooms[i]
		if rd.room_type == Enums.RoomType.NPC and rd.npc_ids.has("hermit"):
			hermit_room = rd
	assert_not_null(hermit_room,
		"hermit_warning.tres marks the hermit ALWAYS — without this, the quest is uncompletable")

	watch_signals(EventBus)

	# NPC rooms don't auto-fire on entry (unlike EVENT/COMBAT) — a real
	# player must walk up and press E. Drive the same real interact dispatch.
	_walk_into_room(dw, hermit_room.id)
	dw._try_interact()
	assert_not_null(dw._room_panel, "walking into the NPC room and interacting must open the real NPC panel")

	var hermit_btn: Button = _find_button_by_text(dw._room_panel, "Gaunt Hermit")
	assert_not_null(hermit_btn, "the panel must list the hermit by their real display_name")
	hermit_btn.pressed.emit()
	await _wait_for_scene_manager()

	var dialogue_scene: Node = get_tree().current_scene
	assert_ne(dialogue_scene, dw,
		"selecting the hermit must push the real dialogue_ui.tscn (real NpcRole routing)")

	# The dialogue UI's own line-by-line/choice mechanics are a separate
	# system with their own coverage — represent "the player finished
	# reading" via the same signal dialogue_ui.gd fires on its last line.
	EventBus.dialogue_ended.emit("hermit")
	assert_signal_emitted_with_parameters(EventBus, "quest_completed", ["hermit_warning"],
		"talking to the real, guaranteed-placed hermit through the real NPC panel must complete the quest")


# =============================================================
# Salvage Run — multi-objective (COLLECT + KILL_ALL)
# =============================================================

func test_salvage_run_playthrough_both_objectives_required() -> void:
	var dw: Node = await _accept_task_and_travel("salvage_run")
	assert_true(dw._dungeon_id.begins_with("salvage_run_"))
	assert_eq(dw._dungeon_data.dungeon_type, Enums.DungeonType.RUINS)

	watch_signals(EventBus)

	# Walk into every EVENT room for real — this is the exact path the user
	# found broken by hand: an earlier version of this test called
	# GameManager.add_quest_item() directly, which proved QuestManager reacts
	# correctly but never proved the DUNGEON actually delivers the item via
	# real room entry (root cause found this way: data/items/materials/ was
	# never in ItemDatabase.ITEM_DIRS, so scrap_metal — and moonberry before
	# it — silently failed ItemDatabase.get_item() every time).
	var event_rooms: int = 0
	for i in range(dw._dungeon_data.rooms.size()):
		var rd: RoomData = dw._dungeon_data.rooms[i]
		if rd.room_type == Enums.RoomType.EVENT:
			_walk_into_room(dw, rd.id)
			event_rooms += 1
	assert_gt(event_rooms, 0, "salvage_run must generate at least one EVENT room to collect from")
	assert_eq(GameManager.party.get_quest_item_count("scrap_metal"), 4,
		"walking into every generated EVENT room must yield exactly the 4 scrap_metal " +
		"the quest asks for — this is the assertion that caught the real ItemDatabase bug")
	assert_signal_not_emitted(EventBus, "quest_completed",
		"COLLECT alone must not complete salvage_run — KILL_ALL is still outstanding")

	# Clear every real combat threat (spine rooms AND any embedded large-room
	# cell) — this fires the real EventBus.dungeon_completed once nothing
	# hostile remains (see is_dungeon_fully_cleared).
	await _clear_all_combat(dw)

	assert_signal_emitted_with_parameters(EventBus, "quest_completed", ["salvage_run"],
		"clearing every real combat threat after collecting all real scrap must complete " +
		"the first multi-objective quest end to end")
