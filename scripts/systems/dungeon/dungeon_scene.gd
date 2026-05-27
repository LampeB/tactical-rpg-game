extends Node
## Root controller for a dungeon visit. Initialises the grid map UI and
## handles room navigation requests from DungeonMapUI.

const _DungeonData := preload("res://scripts/resources/dungeon/dungeon_data.gd")
const _RoomData := preload("res://scripts/resources/dungeon/room_data.gd")
const _DungeonEventData := preload("res://scripts/resources/dungeon/dungeon_event_data.gd")

@onready var _hud: CanvasLayer = $DungeonHUD
@onready var _map_ui: Control = $DungeonHUD/DungeonMapUI
@onready var _room_panel: PanelContainer = $DungeonHUD/RoomPanel
@onready var _room_title: Label = $DungeonHUD/RoomPanel/Margin/VBox/RoomTitle
@onready var _room_desc: Label = $DungeonHUD/RoomPanel/Margin/VBox/RoomDescription
@onready var _confirm_btn: Button = $DungeonHUD/RoomPanel/Margin/VBox/ButtonRow/ConfirmButton
@onready var _cancel_btn: Button = $DungeonHUD/RoomPanel/Margin/VBox/ButtonRow/CancelButton
@onready var _choice_container: VBoxContainer = $DungeonHUD/RoomPanel/Margin/VBox/ChoiceContainer

var _dungeon_id: String = ""
var _dungeon_data: _DungeonData = null
var _navigating: bool = false
var _active_quest_id: String = ""
## Stored when launching a battle so _on_battle_returned can resolve the outcome.
var _last_combat_room_id: String = ""
var _last_combat_is_unique: bool = false
## Snapshot of visible rooms after the last refresh — used to detect newly revealed secret rooms.
var _last_visible_rooms: Array[String] = []
## Callables set before showing the panel; drive what each button does.
var _on_panel_confirm: Callable = Callable()
var _on_panel_cancel: Callable = Callable()


func receive_data(data: Dictionary) -> void:
	if data.has("from_battle"):
		_on_battle_returned(data)
		return
	_dungeon_id = str(data.get("dungeon_id", ""))
	_active_quest_id = str(data.get("quest_id", ""))
	if _dungeon_id.is_empty():
		DebugLogger.log_error("No dungeon_id in receive_data", "DungeonScene")
		return
	var raw: Resource = DungeonManager.get_dungeon_data(_dungeon_id)
	_dungeon_data = raw as _DungeonData
	if not _dungeon_data:
		DebugLogger.log_error("DungeonData not found or invalid for id: %s" % _dungeon_id, "DungeonScene")
		return
	DungeonManager.enter_dungeon(_dungeon_id)
	_enter_room(_dungeon_data.entry_room_id)
	_map_ui.setup(_dungeon_id, _dungeon_data)
	_last_visible_rooms = DungeonManager.get_visible_rooms(_dungeon_id)
	if not EventBus.story_flag_set.is_connected(_on_story_flag_set):
		EventBus.story_flag_set.connect(_on_story_flag_set)
	DebugLogger.log_info("Dungeon loaded: %s" % _dungeon_id, "DungeonScene")


func navigate_to_room(room_id: String) -> void:
	if _dungeon_id.is_empty() or not _dungeon_data or _navigating:
		return
	var state: DungeonManager.DungeonState = DungeonManager.get_or_create_state(_dungeon_id)
	var path: Array[String] = DungeonManager.find_path(_dungeon_id, state.current_room_id, room_id)
	if path.size() <= 1:
		return
	_navigating = true
	_map_ui.set_input_locked(true)
	for i in range(1, path.size()):
		var step_id: String = path[i]
		await _map_ui.move_marker_to(step_id, 0.15).finished
		_enter_room(step_id)
		_map_ui.refresh()
	_navigating = false
	_map_ui.set_input_locked(false)
	_on_room_entered(path[path.size() - 1])


func _on_confirm_pressed() -> void:
	_room_panel.visible = false
	_map_ui.set_input_locked(false)
	if _on_panel_confirm.is_valid():
		_on_panel_confirm.call()


func _on_cancel_pressed() -> void:
	_room_panel.visible = false
	_map_ui.set_input_locked(false)
	if _on_panel_cancel.is_valid():
		_on_panel_cancel.call()


func _on_battle_returned(data: Dictionary) -> void:
	_hud.visible = true
	var victory: bool = data.get("victory", false)
	if not _last_combat_room_id.is_empty():
		DungeonManager.resolve_combat(_dungeon_id, _last_combat_room_id, victory, _last_combat_is_unique)
	_last_combat_room_id = ""
	_last_combat_is_unique = false
	if victory and not _active_quest_id.is_empty():
		_check_kill_all_progress()
	_map_ui.refresh()
	_last_visible_rooms = DungeonManager.get_visible_rooms(_dungeon_id)


func _check_kill_all_progress() -> void:
	var quest: QuestData = QuestManager.get_quest(_active_quest_id)
	if not quest:
		return
	for i in range(quest.objectives.size()):
		var obj: QuestObjective = quest.objectives[i]
		if obj.objective_type != QuestObjective.ObjectiveType.KILL_ALL:
			continue
		if DungeonManager.are_all_combat_rooms_cleared(_dungeon_id):
			QuestManager.update_objective_progress(_active_quest_id, i, obj.target_count)


func _on_story_flag_set(_flag_key: String, _flag_value: String) -> void:
	if not _dungeon_data:
		return
	var before: Array[String] = _last_visible_rooms.duplicate()
	_map_ui.refresh()
	var after: Array[String] = DungeonManager.get_visible_rooms(_dungeon_id)
	_last_visible_rooms = after.duplicate()
	for i in range(after.size()):
		var rid: String = after[i]
		if rid in before:
			continue
		var room: _RoomData = DungeonManager._find_room(_dungeon_data, rid)
		if room and room.is_secret:
			EventBus.show_message.emit("A new path has been revealed.")
			break


func _enter_room(room_id: String) -> void:
	DungeonManager.mark_room_visited(_dungeon_id, room_id)


func _on_room_entered(room_id: String) -> void:
	var room: _RoomData = DungeonManager._find_room(_dungeon_data, room_id)
	if not room:
		return
	match room.room_type:
		Enums.RoomType.EXIT:
			_on_panel_confirm = func(): SceneManager.pop_scene()
			_on_panel_cancel = Callable()
			_show_panel("Leave Dungeon?", "Do you want to leave?", "Leave", "Stay")
		Enums.RoomType.EVENT:
			_fire_room_events(room, room_id)
		Enums.RoomType.COMBAT, Enums.RoomType.BOSS:
			var rs: DungeonManager.RoomState = DungeonManager.get_room_state(_dungeon_id, room_id)
			var is_unique: bool = room.room_type == Enums.RoomType.BOSS
			var already_cleared: bool = rs.unique_encounter_cleared if is_unique else rs.combat_cleared
			if already_cleared:
				return
			if room.encounter_id.is_empty():
				DebugLogger.log_warn("Combat room '%s' has no encounter_id" % room_id, "DungeonScene")
				return
			var enc_path: String = "res://data/encounters/" + room.encounter_id + ".tres"
			if not ResourceLoader.exists(enc_path):
				DebugLogger.log_error("Encounter not found: %s" % enc_path, "DungeonScene")
				return
			var encounter: Resource = load(enc_path)
			_last_combat_room_id = room_id
			_last_combat_is_unique = is_unique
			_hud.visible = false
			var grid_inventories: Dictionary = GameManager.party.grid_inventories if GameManager.party else {}
			SceneManager.push_scene("res://scenes/battle/battle.tscn", {
				"encounter": encounter,
				"grid_inventories": grid_inventories,
				"fight_position": Vector3.ZERO,
				"map_id": "",
			})


## Picks one eligible DungeonEventData from room.events and dispatches it.
## Falls back to first_visit_description when the events array is empty.
func _fire_room_events(room: _RoomData, room_id: String) -> void:
	if room.events.is_empty():
		var rs: DungeonManager.RoomState = DungeonManager.get_room_state(_dungeon_id, room_id)
		if rs.visit_count > 1:
			return
		var desc: String = room.first_visit_description \
			if not room.first_visit_description.is_empty() \
			else "Nothing of interest here."
		_on_panel_confirm = Callable()
		_on_panel_cancel = Callable()
		_show_panel(room.display_name, desc, "Continue", "")
		return
	var rs: DungeonManager.RoomState = DungeonManager.get_room_state(_dungeon_id, room_id)
	var eligible: Array = []
	for i in range(room.events.size()):
		var ev: _DungeonEventData = room.events[i] as _DungeonEventData
		if not ev:
			continue
		if ev.one_shot and not ev.id.is_empty() and ev.id in rs.triggered_event_ids:
			continue
		if not DungeonManager.check_all_conditions(ev.conditions):
			continue
		eligible.append(ev)
	if eligible.is_empty():
		DebugLogger.log_info("No eligible events in room: %s" % room_id, "DungeonScene")
		return
	var total_weight: float = 0.0
	for i in range(eligible.size()):
		var ev: _DungeonEventData = eligible[i]
		total_weight += ev.weight
	var roll: float = randf() * total_weight
	var chosen: _DungeonEventData = eligible[eligible.size() - 1]
	var cumulative: float = 0.0
	for i in range(eligible.size()):
		var ev: _DungeonEventData = eligible[i]
		cumulative += ev.weight
		if roll < cumulative:
			chosen = ev
			break
	if chosen.one_shot and not chosen.id.is_empty():
		DungeonManager.trigger_event(_dungeon_id, room_id, chosen.id)
	_dispatch_event(chosen, room)


func _dispatch_event(ev: _DungeonEventData, room: _RoomData) -> void:
	_on_panel_confirm = Callable()
	_on_panel_cancel = Callable()
	match ev.event_type:
		Enums.DungeonEventType.INSPECTION:
			var text: String = ev.inspection_text \
				if not ev.inspection_text.is_empty() \
				else room.first_visit_description
			_show_panel(room.display_name, text, "Continue", "")
		Enums.DungeonEventType.CLUE:
			if not ev.clue_id.is_empty():
				DungeonManager.collect_clue(ev.clue_id)
			var clue_text: String = "You found something useful." \
				if ev.inspection_text.is_empty() else ev.inspection_text
			_show_panel(room.display_name, clue_text, "Continue", "")
		Enums.DungeonEventType.TRAP:
			_apply_trap_damage(ev.trap_damage, room.display_name)
		Enums.DungeonEventType.LOOT:
			_handle_loot(ev, room.display_name)
		Enums.DungeonEventType.ADD_ITEM:
			_handle_add_item(ev, room.display_name)
		Enums.DungeonEventType.UNLOCK_RECIPE:
			_handle_unlock_recipe(ev, room.display_name)
		Enums.DungeonEventType.CHOICE:
			_handle_choice(ev, room.display_name)
		Enums.DungeonEventType.BLESSING:
			_handle_blessing(ev, room.display_name)
		Enums.DungeonEventType.HIDDEN_PASSAGE:
			_handle_hidden_passage(ev, room.display_name)
		_:
			DebugLogger.log_warn("Event type %d not yet implemented" % ev.event_type, "DungeonScene")


func _apply_trap_damage(damage: int, room_name: String) -> void:
	if damage <= 0 or not GameManager.party:
		return
	var tree: PassiveTreeData = PassiveTreeDatabase.get_passive_tree()
	var squad: Array = GameManager.party.squad
	for i in range(squad.size()):
		var char_id: String = str(squad[i])
		var current_hp: int = GameManager.party.get_current_hp(char_id)
		var new_hp: int = max(1, current_hp - damage)
		GameManager.party.set_current_hp(char_id, new_hp, tree)
	_on_panel_confirm = Callable()
	_on_panel_cancel = Callable()
	_show_panel(room_name, "The party takes %d trap damage!" % damage, "Continue", "")


func _show_panel(title: String, desc: String, confirm_text: String, cancel_text: String) -> void:
	_room_title.text = title
	_room_desc.text = desc
	_cancel_btn.visible = not cancel_text.is_empty()
	_cancel_btn.text = cancel_text
	_confirm_btn.text = confirm_text
	_confirm_btn.visible = true
	_choice_container.visible = false
	_room_panel.visible = true
	_map_ui.set_input_locked(true)


func _show_choice_panel(title: String, prompt: String, options: Array) -> void:
	_room_title.text = title
	_room_desc.text = prompt
	_confirm_btn.visible = false
	_cancel_btn.visible = false
	for child in _choice_container.get_children():
		child.queue_free()
	for i in range(options.size()):
		var opt: DungeonChoiceOption = options[i]
		var btn := Button.new()
		btn.text = opt.label
		btn.custom_minimum_size = Vector2(0, 40)
		var captured_actions: Array = opt.actions
		btn.pressed.connect(func() -> void:
			_execute_actions(captured_actions)
			_close_panel()
		)
		_choice_container.add_child(btn)
	_choice_container.visible = true
	_room_panel.visible = true
	_map_ui.set_input_locked(true)


func _close_panel() -> void:
	_room_panel.visible = false
	_map_ui.set_input_locked(false)


func _execute_actions(actions: Array) -> void:
	for i in range(actions.size()):
		var action: DungeonAction = actions[i]
		match action.action_type:
			Enums.DungeonActionType.SET_STORY_FLAG:
				if not action.story_flag_key.is_empty():
					GameManager.set_flag(action.story_flag_key, action.story_flag_value)
			Enums.DungeonActionType.GIVE_ITEM:
				if not action.item_id.is_empty():
					var item: ItemData = ItemDatabase.get_item(action.item_id)
					if item and GameManager.party:
						if item.is_quest_item:
							GameManager.add_quest_item(action.item_id)
						else:
							GameManager.party.add_to_stash(item)
							EventBus.inventory_changed.emit("")
			Enums.DungeonActionType.GIVE_GOLD:
				if action.gold_amount > 0:
					GameManager.add_gold(action.gold_amount)
			Enums.DungeonActionType.GIVE_CLUE:
				if not action.clue_id.is_empty():
					DungeonManager.collect_clue(action.clue_id)
			Enums.DungeonActionType.SHOW_INSPECTION:
				_show_panel("", action.inspection_text, "Continue", "")


# === Event handlers ===

func _handle_loot(ev: _DungeonEventData, room_name: String) -> void:
	if not ev.loot_table or not GameManager.party:
		_show_panel(room_name, "The chest is empty.", "Continue", "")
		return
	var items: Array = LootGenerator.roll_table(ev.loot_table)
	for i in range(items.size()):
		GameManager.party.add_to_stash(items[i])
	if items.size() > 0:
		EventBus.inventory_changed.emit("")
	var names: PackedStringArray = PackedStringArray()
	for i in range(items.size()):
		names.append((items[i] as ItemData).display_name)
	var desc: String = "You open the chest and find:\n" + "\n".join(names) \
		if items.size() > 0 else "You open the chest — it's empty."
	_show_panel(room_name, desc, "Take All", "")


func _handle_add_item(ev: _DungeonEventData, room_name: String) -> void:
	if ev.add_item_id.is_empty() or not GameManager.party:
		return
	var item: ItemData = ItemDatabase.get_item(ev.add_item_id)
	if not item:
		DebugLogger.log_warn("ADD_ITEM: item not found: %s" % ev.add_item_id, "DungeonScene")
		return
	var qty: int = max(1, ev.add_item_quantity)
	if item.is_quest_item:
		GameManager.add_quest_item(ev.add_item_id, qty)
	else:
		for i in range(qty):
			GameManager.party.add_to_stash(item)
		EventBus.inventory_changed.emit("")
	var qty_text: String = "x%d " % qty if qty > 1 else ""
	_show_panel(room_name, "You found %s%s." % [qty_text, item.display_name], "Continue", "")


func _handle_unlock_recipe(ev: _DungeonEventData, room_name: String) -> void:
	if ev.unlock_recipe_flag.is_empty():
		return
	GameManager.set_flag(ev.unlock_recipe_flag, true)
	var recipe_text: String = ev.unlock_recipe_name \
		if not ev.unlock_recipe_name.is_empty() else "a new recipe"
	_show_panel(room_name,
		"You found a worn tome.\nYou now know how to craft: %s." % recipe_text,
		"Continue", "")


func _handle_choice(ev: _DungeonEventData, room_name: String) -> void:
	if ev.choice_options.is_empty():
		return
	var prompt: String = ev.choice_prompt \
		if not ev.choice_prompt.is_empty() else "What do you do?"
	_show_choice_panel(room_name, prompt, ev.choice_options)


func _handle_blessing(ev: _DungeonEventData, room_name: String) -> void:
	if not ev.blessing_flag.is_empty():
		GameManager.set_flag(ev.blessing_flag, true)
	var text: String = ev.blessing_text \
		if not ev.blessing_text.is_empty() else "You feel a warm, reassuring presence."
	_show_panel(room_name, text, "Continue", "")


func _handle_hidden_passage(ev: _DungeonEventData, room_name: String) -> void:
	if not ev.passage_flag.is_empty():
		GameManager.set_flag(ev.passage_flag, true)
	var text: String = ev.passage_text \
		if not ev.passage_text.is_empty() \
		else "You notice a gap behind a loose stone. A hidden passage."
	_show_panel(room_name, text, "Continue", "")
