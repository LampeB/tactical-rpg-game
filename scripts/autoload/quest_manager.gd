extends Node
## Autoload that loads all quests, tracks active/completed state,
## auto-updates objective progress from EventBus signals, and awards rewards.
## All quest state lives in GameManager.story_flags (auto-persisted by SaveManager).
##
## Multi-phase quests (QuestData.phases non-empty):
##   - Current phase index stored as "quest_{id}_phase" (int, 0-based)
##   - Objective progress flags keyed as "quest_{id}_p{n}_obj_{i}"
##   - Completing all objectives of phase N auto-advances to phase N+1
##   - Final phase completion marks the quest done normally

const QUEST_DIR := "res://data/quests/"

var _quests: Dictionary = {}  # quest_id -> QuestData


func _ready() -> void:
	_load_all_quests()
	_connect_signals()
	DebugLogger.log_info("Loaded %d quests" % _quests.size(), "QuestManager")


# === Loading ===

func _load_all_quests() -> void:
	var dir := DirAccess.open(QUEST_DIR)
	if not dir:
		DebugLogger.log_warn("Quest directory not found: %s" % QUEST_DIR, "QuestManager")
		return

	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".tres"):
			var full_path := QUEST_DIR + file_name
			var quest := load(full_path) as QuestData
			if quest:
				if quest.id.is_empty():
					quest.id = file_name.get_basename()
				_register_quest(quest)
			else:
				DebugLogger.log_warn("Failed to load quest: %s" % full_path, "QuestManager")
		file_name = dir.get_next()
	dir.list_dir_end()


func _register_quest(quest: QuestData) -> void:
	if _quests.has(quest.id):
		DebugLogger.log_warn("Duplicate quest ID: %s" % quest.id, "QuestManager")
	_quests[quest.id] = quest


func reload() -> void:
	_quests.clear()
	_load_all_quests()
	DebugLogger.log_info("Reloaded %d quests" % _quests.size(), "QuestManager")


# === Lookup ===

func get_quest(quest_id: String) -> QuestData:
	if _quests.has(quest_id):
		return _quests[quest_id]
	DebugLogger.log_warn("Quest not found: %s" % quest_id, "QuestManager")
	return null


func get_all_quests() -> Array:
	return _quests.values()


func has_quest(quest_id: String) -> bool:
	return _quests.has(quest_id)


# === State Queries (via GameManager.story_flags) ===

func is_quest_active(quest_id: String) -> bool:
	var accepted: bool = GameManager.get_flag("quest_%s_accepted" % quest_id, false)
	var completed: bool = GameManager.get_flag("quest_%s_completed" % quest_id, false)
	return accepted and not completed


func is_quest_completed(quest_id: String) -> bool:
	return GameManager.get_flag("quest_%s_completed" % quest_id, false)


func is_quest_available(quest_id: String) -> bool:
	var quest: QuestData = get_quest(quest_id)
	if not quest:
		return false
	if GameManager.get_flag("quest_%s_accepted" % quest_id, false):
		return false
	if not quest.is_repeatable and GameManager.get_flag("quest_%s_completed" % quest_id, false):
		return false
	return _are_prerequisites_met(quest)


func get_active_quests() -> Array:
	var result: Array = []
	for quest_id in _quests:
		if is_quest_active(quest_id):
			result.append(_quests[quest_id])
	return result


func get_completed_quests() -> Array:
	var result: Array = []
	for quest_id in _quests:
		if is_quest_completed(quest_id):
			result.append(_quests[quest_id])
	return result


func get_available_quests() -> Array:
	var result: Array = []
	for quest_id in _quests:
		if is_quest_available(quest_id):
			result.append(_quests[quest_id])
	return result


## Check if a quest's current objectives are all complete (ready to turn in).
func is_quest_ready_to_complete(quest_id: String) -> bool:
	var quest: QuestData = get_quest(quest_id)
	if not quest or not is_quest_active(quest_id):
		return false
	return _are_all_objectives_complete(quest)


# === Phase Queries ===

## Returns the 0-based index of the active phase for a multi-phase quest.
## Always returns 0 for single-phase quests (safe to call on either type).
func get_quest_phase_index(quest_id: String) -> int:
	return _get_current_phase_idx(quest_id)


## Returns the dungeon_template for the active phase (or root field for single-phase quests).
func get_active_dungeon_template(quest_id: String) -> String:
	var quest: QuestData = get_quest(quest_id)
	if not quest:
		return ""
	if quest.phases.is_empty():
		return quest.dungeon_template
	var phase: QuestPhaseData = _get_current_phase(quest)
	return phase.dungeon_template if phase else ""


# === Actions ===

func accept_quest(quest_id: String) -> void:
	var quest: QuestData = get_quest(quest_id)
	if not quest:
		return
	if GameManager.get_flag("quest_%s_accepted" % quest_id, false):
		DebugLogger.log_warn("Quest already accepted: %s" % quest_id, "QuestManager")
		return

	GameManager.set_flag("quest_%s_accepted" % quest_id, true)

	if not quest.phases.is_empty():
		GameManager.set_flag("quest_%s_phase" % quest_id, 0)

	var objectives: Array = _get_active_objectives(quest)
	for i in range(objectives.size()):
		var obj: QuestObjective = objectives[i]
		var flag := _objective_flag(quest_id, i)
		obj.progress_flag = flag
		GameManager.set_flag(flag, 0)

	DebugLogger.log_info("Quest accepted: %s" % quest.display_name, "QuestManager")
	EventBus.quest_accepted.emit(quest_id)


func complete_quest(quest_id: String) -> void:
	var quest: QuestData = get_quest(quest_id)
	if not quest:
		return
	if not is_quest_active(quest_id):
		DebugLogger.log_warn("Cannot complete quest (not active): %s" % quest_id, "QuestManager")
		return
	if not _are_all_objectives_complete(quest):
		DebugLogger.log_warn("Cannot complete quest (objectives incomplete): %s" % quest_id, "QuestManager")
		return

	# Determine rewards from current phase or root
	var phase: QuestPhaseData = _get_current_phase(quest)
	var gold: int  = phase.reward_gold  if phase else quest.reward_gold
	var xp: int    = phase.reward_xp    if phase else quest.reward_xp
	var items: Array = phase.reward_items if phase else quest.reward_items

	if gold > 0:
		GameManager.add_gold(gold)
	for i in range(items.size()):
		var item: ItemData = items[i]
		if not GameManager.party.add_to_stash(item):
			DebugLogger.log_warn("Stash full, quest reward lost: %s" % item.display_name, "QuestManager")
	if xp > 0:
		var phase_idx: int = _get_current_phase_idx(quest_id)
		var xp_key: String = "quest_%s_xp_%d" % [quest_id, phase_idx] if phase else "quest_%s_xp_awarded" % quest_id
		GameManager.set_flag(xp_key, xp)

	# Consume quest items for COLLECT objectives
	if GameManager.party:
		var objectives: Array = _get_active_objectives(quest)
		for i in range(objectives.size()):
			var obj: QuestObjective = objectives[i]
			if obj.objective_type == QuestObjective.ObjectiveType.COLLECT:
				var held: int = GameManager.party.get_quest_item_count(obj.target_id)
				if held > 0:
					GameManager.party.remove_quest_item(obj.target_id, obj.target_count)

	# Multi-phase: advance to next phase instead of fully completing
	if not quest.phases.is_empty():
		var phase_idx: int = _get_current_phase_idx(quest_id)
		if phase_idx < quest.phases.size() - 1:
			_advance_phase(quest_id)
			return

	# Final completion
	GameManager.set_flag("quest_%s_completed" % quest_id, true)
	DebugLogger.log_info("Quest completed: %s (gold: %d, items: %d)" % [
		quest.display_name, gold, items.size()
	], "QuestManager")
	EventBus.quest_completed.emit(quest_id)

	if quest.is_repeatable:
		GameManager.set_flag("quest_%s_accepted" % quest_id, false)
		GameManager.set_flag("quest_%s_completed" % quest_id, false)
		var all_objectives: Array = _get_active_objectives(quest)
		for i in range(all_objectives.size()):
			GameManager.set_flag(_objective_flag(quest_id, i), 0)
		DebugLogger.log_info("Repeatable quest reset: %s" % quest_id, "QuestManager")

	_check_newly_available_quests()


func update_objective_progress(quest_id: String, obj_index: int, value: int) -> void:
	var quest: QuestData = get_quest(quest_id)
	if not quest:
		return

	var objectives: Array = _get_active_objectives(quest)
	if obj_index < 0 or obj_index >= objectives.size():
		return

	var obj: QuestObjective = objectives[obj_index]
	var flag := _objective_flag(quest_id, obj_index)
	var old_value: int = GameManager.get_flag(flag, 0)
	if value <= old_value:
		return

	var clamped: int = mini(value, obj.target_count)
	GameManager.set_flag(flag, clamped)
	EventBus.quest_progressed.emit(quest_id, obj_index, clamped, obj.target_count)
	DebugLogger.log_info("Quest progress: %s obj %d — %d/%d" % [
		quest_id, obj_index, clamped, obj.target_count
	], "QuestManager")

	# Auto-complete when objectives done and no turn-in NPC required
	if quest.turn_in_npc_id.is_empty() and _are_all_objectives_complete(quest):
		complete_quest(quest_id)


# === Signal Connections ===

func _connect_signals() -> void:
	EventBus.combat_ended.connect(_on_combat_ended)
	EventBus.dialogue_ended.connect(_on_dialogue_ended)
	EventBus.inventory_changed.connect(_on_inventory_changed)
	EventBus.quest_item_collected.connect(_on_quest_item_collected)
	EventBus.game_loaded.connect(_on_game_loaded)
	EventBus.story_flag_set.connect(_on_story_flag_set)
	EventBus.dungeon_completed.connect(_on_dungeon_completed)


func _on_combat_ended(victory: bool, defeated_enemy_ids: Array) -> void:
	if not victory or defeated_enemy_ids.is_empty():
		return

	var active: Array = get_active_quests()
	for qi in range(active.size()):
		var quest: QuestData = active[qi]
		var objectives: Array = _get_active_objectives(quest)
		for oi in range(objectives.size()):
			var obj: QuestObjective = objectives[oi]
			if obj.objective_type == QuestObjective.ObjectiveType.KILL or obj.objective_type == QuestObjective.ObjectiveType.DEFEAT_BOSS:
				var flag := _objective_flag(quest.id, oi)
				var progress: int = GameManager.get_flag(flag, 0)
				if progress >= obj.target_count:
					continue
				var count: int = 0
				for ei in range(defeated_enemy_ids.size()):
					if defeated_enemy_ids[ei] == obj.target_id:
						count += 1
				if count > 0:
					update_objective_progress(quest.id, oi, progress + count)


## Fires when dungeon_world signals every combat threat in the current run
## is cleared (see DungeonWorld.is_dungeon_fully_cleared). Progresses
## KILL_ALL objectives — "clear everything hostile in THIS dungeon run".
## Scoped to the triggering quest only: a generated run's id is always
## "<quest_id>_<ticks>" (see travel_map.gd _enter_dungeon), and an authored
## dungeon's id equals dungeon_template directly — either way, an unrelated
## active quest's KILL_ALL must not complete just because some OTHER
## dungeon the player is also mid-run in happened to clear.
func _on_dungeon_completed(dungeon_id: String) -> void:
	var active: Array = get_active_quests()
	for qi in range(active.size()):
		var quest: QuestData = active[qi]
		var template: String = get_active_dungeon_template(quest.id)
		if template.is_empty():
			continue
		var is_this_quests_run: bool = dungeon_id == template \
			or dungeon_id.begins_with(quest.id + "_")
		if not is_this_quests_run:
			continue
		var objectives: Array = _get_active_objectives(quest)
		for oi in range(objectives.size()):
			var obj: QuestObjective = objectives[oi]
			if obj.objective_type == QuestObjective.ObjectiveType.KILL_ALL:
				var flag := _objective_flag(quest.id, oi)
				var progress: int = GameManager.get_flag(flag, 0)
				if progress < obj.target_count:
					update_objective_progress(quest.id, oi, progress + 1)


func _on_dialogue_ended(npc_id: String) -> void:
	var active: Array = get_active_quests()
	for qi in range(active.size()):
		var quest: QuestData = active[qi]
		var objectives: Array = _get_active_objectives(quest)
		for oi in range(objectives.size()):
			var obj: QuestObjective = objectives[oi]
			if obj.objective_type == QuestObjective.ObjectiveType.TALK_TO and obj.target_id == npc_id:
				update_objective_progress(quest.id, oi, 1)


func _on_inventory_changed(_character_id: String) -> void:
	var active: Array = get_active_quests()
	for qi in range(active.size()):
		var quest: QuestData = active[qi]
		var objectives: Array = _get_active_objectives(quest)
		for oi in range(objectives.size()):
			var obj: QuestObjective = objectives[oi]
			if obj.objective_type == QuestObjective.ObjectiveType.COLLECT:
				var count: int = _count_items_in_party(obj.target_id)
				update_objective_progress(quest.id, oi, count)


func _on_quest_item_collected(item_id: String) -> void:
	if not GameManager.party:
		return
	var count: int = GameManager.party.get_quest_item_count(item_id)
	var active: Array = get_active_quests()
	for qi in range(active.size()):
		var quest: QuestData = active[qi]
		var objectives: Array = _get_active_objectives(quest)
		for oi in range(objectives.size()):
			var obj: QuestObjective = objectives[oi]
			if obj.objective_type == QuestObjective.ObjectiveType.COLLECT and obj.target_id == item_id:
				update_objective_progress(quest.id, oi, count)


func _on_story_flag_set(flag_key: String, _flag_value: String) -> void:
	var active: Array = get_active_quests()
	for qi in range(active.size()):
		var quest: QuestData = active[qi]
		var objectives: Array = _get_active_objectives(quest)
		for oi in range(objectives.size()):
			var obj: QuestObjective = objectives[oi]
			if obj.objective_type == QuestObjective.ObjectiveType.SET_FLAG and obj.target_id == flag_key:
				var flag: String = _objective_flag(quest.id, oi)
				var progress: int = GameManager.get_flag(flag, 0)
				if progress < obj.target_count:
					update_objective_progress(quest.id, oi, progress + 1)


func _on_game_loaded() -> void:
	for quest_id in _quests:
		if is_quest_active(quest_id):
			var quest: QuestData = _quests[quest_id]
			var objectives: Array = _get_active_objectives(quest)
			for oi in range(objectives.size()):
				objectives[oi].progress_flag = _objective_flag(quest_id, oi)
	_check_newly_available_quests()


# === Phase Helpers ===

func _get_current_phase_idx(quest_id: String) -> int:
	return GameManager.get_flag("quest_%s_phase" % quest_id, 0)


func _get_current_phase(quest: QuestData) -> QuestPhaseData:
	if quest.phases.is_empty():
		return null
	var idx: int = _get_current_phase_idx(quest.id)
	if idx >= quest.phases.size():
		return null
	return quest.phases[idx]


func _get_active_objectives(quest: QuestData) -> Array:
	if quest.phases.is_empty():
		return quest.objectives
	var phase: QuestPhaseData = _get_current_phase(quest)
	if not phase:
		return []
	return phase.objectives


## Public read access (HUD tracker, journal): objectives of the active phase.
func get_active_objectives(quest_id: String) -> Array:
	var quest: QuestData = get_quest(quest_id)
	if not quest:
		return []
	return _get_active_objectives(quest)


## Public read access: current progress value of one active objective.
func get_objective_progress(quest_id: String, obj_index: int) -> int:
	return int(GameManager.get_flag(_objective_flag(quest_id, obj_index), 0))


func _advance_phase(quest_id: String) -> void:
	var quest: QuestData = get_quest(quest_id)
	if not quest or quest.phases.is_empty():
		return

	var new_idx: int = _get_current_phase_idx(quest_id) + 1
	GameManager.set_flag("quest_%s_phase" % quest_id, new_idx)

	var new_objectives: Array = _get_active_objectives(quest)
	for i in range(new_objectives.size()):
		var obj: QuestObjective = new_objectives[i]
		var flag: String = _objective_flag(quest_id, i)
		obj.progress_flag = flag
		GameManager.set_flag(flag, 0)

	DebugLogger.log_info("Quest phase advanced: %s → phase %d (%s)" % [
		quest_id, new_idx, quest.phases[new_idx].display_name
	], "QuestManager")
	EventBus.quest_phase_advanced.emit(quest_id, new_idx)


# === Helpers ===

func _objective_flag(quest_id: String, obj_index: int) -> String:
	var quest: QuestData = get_quest(quest_id)
	if quest and not quest.phases.is_empty():
		var phase_idx: int = _get_current_phase_idx(quest_id)
		return "quest_%s_p%d_obj_%d" % [quest_id, phase_idx, obj_index]
	return "quest_%s_obj_%d" % [quest_id, obj_index]


func _are_prerequisites_met(quest: QuestData) -> bool:
	for i in range(quest.required_flags.size()):
		if not GameManager.get_flag(quest.required_flags[i], false):
			return false
	for i in range(quest.prerequisite_quest_ids.size()):
		if not GameManager.get_flag("quest_%s_completed" % quest.prerequisite_quest_ids[i], false):
			return false
	return true


func _are_all_objectives_complete(quest: QuestData) -> bool:
	var objectives: Array = _get_active_objectives(quest)
	for i in range(objectives.size()):
		var flag := _objective_flag(quest.id, i)
		var progress: int = GameManager.get_flag(flag, 0)
		if progress < objectives[i].target_count:
			return false
	return true


func _count_items_in_party(item_id: String) -> int:
	var count: int = 0
	if not GameManager.party:
		return 0
	for item in GameManager.party.stash:
		if item.id == item_id:
			count += 1
	for char_id in GameManager.party.grid_inventories:
		var grid: GridInventory = GameManager.party.grid_inventories[char_id]
		for placed in grid.placed_items:
			if placed.item_data.id == item_id:
				count += 1
	return count


## Returns true if this NPC has any quest available to offer.
func npc_has_available_quest(npc_id: String) -> bool:
	for quest_id in _quests:
		var quest: QuestData = _quests[quest_id]
		if quest.quest_giver_npc_id == npc_id and is_quest_available(quest_id):
			return true
	return false


## Returns true if this NPC has any quest ready to turn in.
func npc_has_turn_in_quest(npc_id: String) -> bool:
	for quest_id in _quests:
		var quest: QuestData = _quests[quest_id]
		if quest.turn_in_npc_id == npc_id and is_quest_ready_to_complete(quest_id):
			return true
	return false


## Returns true if this NPC has any active (in-progress) quest.
func npc_has_active_quest(npc_id: String) -> bool:
	for quest_id in _quests:
		var quest: QuestData = _quests[quest_id]
		var is_giver := quest.quest_giver_npc_id == npc_id
		var is_turn_in := quest.turn_in_npc_id == npc_id
		if (is_giver or is_turn_in) and is_quest_active(quest_id) and not is_quest_ready_to_complete(quest_id):
			return true
	return false


func _check_newly_available_quests() -> void:
	for quest_id in _quests:
		if is_quest_available(quest_id):
			EventBus.quest_available.emit(quest_id)
