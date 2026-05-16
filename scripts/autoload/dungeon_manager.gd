extends Node
## Manages all active dungeon states, tracks collected clues globally,
## evaluates unlock conditions, and provides serializable state for SaveManager.

const _UnlockCondition = preload("res://scripts/resources/dungeon/unlock_condition.gd")
const _ClueData = preload("res://scripts/resources/dungeon/clue_data.gd")
const _DungeonData = preload("res://scripts/resources/dungeon/dungeon_data.gd")
const _HallwayData = preload("res://scripts/resources/dungeon/hallway_data.gd")

## Emitted when a clue is collected. Passes the full ClueData resource.
signal clue_collected(clue: Resource)
## Emitted when a locked hallway becomes passable.
signal path_unlocked(dungeon_id: String, hallway_id: String)
## Emitted when a dungeon's completion conditions are met.
signal dungeon_completed(dungeon_id: String)


## Runtime state for a single dungeon. Not a Resource — held in memory and serialized manually.
class DungeonState:
	var dungeon_id: String = ""
	var explored_room_ids: Array[String] = []
	var explored_hallway_ids: Array[String] = []
	var unlocked_hallway_ids: Array[String] = []
	var triggered_event_ids: Array[String] = []
	var room_states: Dictionary = {}  # room_id (String) -> RoomState
	var is_complete: bool = false


## Runtime state for a single visited room.
class RoomState:
	var room_id: String = ""
	var visit_count: int = 0
	var combat_cleared: bool = false           # session-only; resets on dungeon re-entry
	var unique_encounter_cleared: bool = false  # permanent
	var triggered_interactable_ids: Array[String] = []
	var triggered_event_ids: Array[String] = []


var active_states: Dictionary = {}       # dungeon_id (String) -> DungeonState
var collected_clue_ids: Array[String] = []
var _current_dungeon_id: String = ""


func _ready() -> void:
	DebugLogger.log_info("DungeonManager ready", "DungeonManager")


# === Entry / Exit ===

func enter_dungeon(dungeon_id: String) -> void:
	_current_dungeon_id = dungeon_id
	var state: DungeonState = get_or_create_state(dungeon_id)
	# Reset session-only combat flags on every re-entry
	var room_ids: Array = state.room_states.keys()
	for i in range(room_ids.size()):
		var rs: RoomState = state.room_states[str(room_ids[i])]
		rs.combat_cleared = false
	EventBus.dungeon_entered.emit(dungeon_id)
	DebugLogger.log_info("Entered dungeon: %s" % dungeon_id, "DungeonManager")


func exit_dungeon() -> void:
	if _current_dungeon_id.is_empty():
		return
	EventBus.dungeon_exited.emit(_current_dungeon_id)
	DebugLogger.log_info("Exited dungeon: %s" % _current_dungeon_id, "DungeonManager")
	_current_dungeon_id = ""


# === State Access ===

func get_or_create_state(dungeon_id: String) -> DungeonState:
	if not active_states.has(dungeon_id):
		var state: DungeonState = DungeonState.new()
		state.dungeon_id = dungeon_id
		active_states[dungeon_id] = state
	return active_states[dungeon_id]


func get_room_state(dungeon_id: String, room_id: String) -> RoomState:
	var dungeon_state: DungeonState = get_or_create_state(dungeon_id)
	if not dungeon_state.room_states.has(room_id):
		var rs: RoomState = RoomState.new()
		rs.room_id = room_id
		dungeon_state.room_states[room_id] = rs
	return dungeon_state.room_states[room_id]


# === Navigation Tracking ===

func mark_room_visited(dungeon_id: String, room_id: String) -> void:
	var rs: RoomState = get_room_state(dungeon_id, room_id)
	rs.visit_count += 1
	var state: DungeonState = get_or_create_state(dungeon_id)
	if not room_id in state.explored_room_ids:
		state.explored_room_ids.append(room_id)
	EventBus.room_entered.emit(dungeon_id, room_id)


func mark_hallway_traversed(dungeon_id: String, hallway_id: String) -> void:
	var state: DungeonState = get_or_create_state(dungeon_id)
	if not hallway_id in state.explored_hallway_ids:
		state.explored_hallway_ids.append(hallway_id)


# === Events & Interactables ===

func trigger_event(dungeon_id: String, room_id: String, event_id: String) -> void:
	var rs: RoomState = get_room_state(dungeon_id, room_id)
	if not event_id in rs.triggered_event_ids:
		rs.triggered_event_ids.append(event_id)
	var state: DungeonState = get_or_create_state(dungeon_id)
	if not event_id in state.triggered_event_ids:
		state.triggered_event_ids.append(event_id)


func trigger_interactable(dungeon_id: String, room_id: String, interactable_id: String) -> void:
	var rs: RoomState = get_room_state(dungeon_id, room_id)
	if not interactable_id in rs.triggered_interactable_ids:
		rs.triggered_interactable_ids.append(interactable_id)


# === Clues ===

func collect_clue(clue_id: String) -> void:
	if has_clue(clue_id):
		return
	collected_clue_ids.append(clue_id)
	var path: String = "res://data/dungeons/clues/" + clue_id + ".tres"
	if ResourceLoader.exists(path):
		var clue_resource: Resource = load(path)
		clue_collected.emit(clue_resource)
		var cd: _ClueData = clue_resource as _ClueData
		if cd and not cd.sets_story_flag.is_empty():
			GameManager.story_flags[cd.sets_story_flag] = "true"
	else:
		DebugLogger.log_warn("ClueData not found at: %s" % path, "DungeonManager")
	EventBus.clue_collected.emit(clue_id)
	DebugLogger.log_info("Clue collected: %s" % clue_id, "DungeonManager")


func has_clue(clue_id: String) -> bool:
	return clue_id in collected_clue_ids


# === Combat ===

func resolve_combat(dungeon_id: String, room_id: String, victory: bool, is_unique: bool) -> void:
	if not victory:
		DebugLogger.log_info("Combat defeat — dungeon: %s, room: %s" % [dungeon_id, room_id], "DungeonManager")
		return
	var rs: RoomState = get_room_state(dungeon_id, room_id)
	if is_unique:
		rs.unique_encounter_cleared = true
	else:
		rs.combat_cleared = true
	DebugLogger.log_info("Combat resolved — dungeon: %s, room: %s, unique: %s" % [dungeon_id, room_id, str(is_unique)], "DungeonManager")


# === Path Unlocks ===

func unlock_path(dungeon_id: String, hallway_id: String) -> void:
	var state: DungeonState = get_or_create_state(dungeon_id)
	if not hallway_id in state.unlocked_hallway_ids:
		state.unlocked_hallway_ids.append(hallway_id)
	path_unlocked.emit(dungeon_id, hallway_id)
	EventBus.path_unlocked.emit(dungeon_id, hallway_id)
	DebugLogger.log_info("Path unlocked — dungeon: %s, hallway: %s" % [dungeon_id, hallway_id], "DungeonManager")


# === Condition Evaluation ===

func check_condition(condition: _UnlockCondition) -> bool:
	var base_result: bool = false
	match condition.condition_type:
		Enums.ConditionType.STORY_FLAG:
			var stored: String = str(GameManager.story_flags.get(condition.story_flag_key, ""))
			if condition.story_flag_value.is_empty():
				base_result = not stored.is_empty() and stored != "false"
			else:
				base_result = stored == condition.story_flag_value
		Enums.ConditionType.HAS_CLUE:
			base_result = has_clue(condition.clue_id)
		Enums.ConditionType.ROOM_VISITED:
			if not _current_dungeon_id.is_empty():
				var rs: RoomState = get_room_state(_current_dungeon_id, condition.room_id)
				base_result = rs.visit_count >= condition.min_visit_count
		Enums.ConditionType.NEGATION:
			# NEGATION type without an inner_condition field — use negated=true on a standard condition instead
			DebugLogger.log_warn("ConditionType.NEGATION used without inner_condition; use negated=true", "DungeonManager")
		_:
			DebugLogger.log_warn("Unknown ConditionType: %d" % condition.condition_type, "DungeonManager")
	return not base_result if condition.negated else base_result


## Returns true if all conditions pass. An empty array is always true (no conditions = unlocked).
func check_all_conditions(conditions: Array) -> bool:
	for i in range(conditions.size()):
		var condition: _UnlockCondition = conditions[i] as _UnlockCondition
		if not condition:
			DebugLogger.log_warn("Non-UnlockCondition at index %d in conditions array" % i, "DungeonManager")
			continue
		if not check_condition(condition):
			return false
	return true


# === Exits ===

## Returns all HallwayData connected to room_id that the party can currently traverse.
## Locked hallways are included only if their unlock_conditions pass or they've been manually unlocked.
func get_available_exits(dungeon_id: String, room_id: String) -> Array:
	var dungeon_data: Resource = _load_dungeon_data(dungeon_id)
	if not dungeon_data:
		return []
	var dd: _DungeonData = dungeon_data as _DungeonData
	if not dd:
		DebugLogger.log_error("Loaded resource is not a DungeonData: %s" % dungeon_id, "DungeonManager")
		return []
	var state: DungeonState = get_or_create_state(dungeon_id)
	var result: Array = []
	for i in range(dd.hallways.size()):
		var hallway: _HallwayData = dd.hallways[i] as _HallwayData
		if not hallway:
			continue
		if hallway.from_room_id != room_id and hallway.to_room_id != room_id:
			continue
		if hallway.unlock_conditions.is_empty() or hallway.id in state.unlocked_hallway_ids:
			result.append(hallway)
		elif check_all_conditions(hallway.unlock_conditions):
			result.append(hallway)
	return result


## Evaluates a dungeon's completion_conditions and marks it complete if they all pass.
func check_dungeon_completion(dungeon_id: String) -> void:
	var state: DungeonState = get_or_create_state(dungeon_id)
	if state.is_complete:
		return
	var dungeon_data: Resource = _load_dungeon_data(dungeon_id)
	if not dungeon_data:
		return
	var dd: _DungeonData = dungeon_data as _DungeonData
	if not dd:
		return
	if check_all_conditions(dd.completion_conditions):
		state.is_complete = true
		dungeon_completed.emit(dungeon_id)
		EventBus.dungeon_completed.emit(dungeon_id)
		DebugLogger.log_info("Dungeon completed: %s" % dungeon_id, "DungeonManager")


# === Serialization ===

func serialize() -> Dictionary:
	var states_dict: Dictionary = {}
	var dungeon_ids: Array = active_states.keys()
	for i in range(dungeon_ids.size()):
		var did: String = str(dungeon_ids[i])
		var state: DungeonState = active_states[did]
		states_dict[did] = _serialize_dungeon_state(state)
	return {
		"collected_clue_ids": collected_clue_ids.duplicate(),
		"active_states": states_dict,
	}


func deserialize(data: Dictionary) -> void:
	active_states.clear()
	collected_clue_ids.clear()
	var clue_ids: Array = data.get("collected_clue_ids", [])
	for i in range(clue_ids.size()):
		collected_clue_ids.append(str(clue_ids[i]))
	var states_data: Dictionary = data.get("active_states", {})
	var dungeon_ids: Array = states_data.keys()
	for i in range(dungeon_ids.size()):
		var did: String = str(dungeon_ids[i])
		var state_data: Dictionary = states_data[did]
		var state: DungeonState = _deserialize_dungeon_state(did, state_data)
		active_states[did] = state
	DebugLogger.log_info("DungeonManager deserialized — dungeons: %d, clues: %d" % [
		active_states.size(), collected_clue_ids.size()
	], "DungeonManager")


# === Private Helpers ===

func _load_dungeon_data(dungeon_id: String) -> Resource:
	var path: String = "res://data/dungeons/" + dungeon_id + ".tres"
	if not ResourceLoader.exists(path):
		DebugLogger.log_error("DungeonData not found: %s" % path, "DungeonManager")
		return null
	return load(path)


func _serialize_dungeon_state(state: DungeonState) -> Dictionary:
	var room_states_dict: Dictionary = {}
	var room_ids: Array = state.room_states.keys()
	for i in range(room_ids.size()):
		var rid: String = str(room_ids[i])
		var rs: RoomState = state.room_states[rid]
		room_states_dict[rid] = {
			"visit_count": rs.visit_count,
			"unique_encounter_cleared": rs.unique_encounter_cleared,
			"triggered_interactable_ids": rs.triggered_interactable_ids.duplicate(),
			"triggered_event_ids": rs.triggered_event_ids.duplicate(),
		}
	return {
		"dungeon_id": state.dungeon_id,
		"explored_room_ids": state.explored_room_ids.duplicate(),
		"explored_hallway_ids": state.explored_hallway_ids.duplicate(),
		"unlocked_hallway_ids": state.unlocked_hallway_ids.duplicate(),
		"triggered_event_ids": state.triggered_event_ids.duplicate(),
		"room_states": room_states_dict,
		"is_complete": state.is_complete,
	}


func _deserialize_dungeon_state(dungeon_id: String, data: Dictionary) -> DungeonState:
	var state: DungeonState = DungeonState.new()
	state.dungeon_id = dungeon_id
	state.is_complete = bool(data.get("is_complete", false))
	var explored_rooms: Array = data.get("explored_room_ids", [])
	for i in range(explored_rooms.size()):
		state.explored_room_ids.append(str(explored_rooms[i]))
	var explored_hallways: Array = data.get("explored_hallway_ids", [])
	for i in range(explored_hallways.size()):
		state.explored_hallway_ids.append(str(explored_hallways[i]))
	var unlocked_hallways: Array = data.get("unlocked_hallway_ids", [])
	for i in range(unlocked_hallways.size()):
		state.unlocked_hallway_ids.append(str(unlocked_hallways[i]))
	var triggered_events: Array = data.get("triggered_event_ids", [])
	for i in range(triggered_events.size()):
		state.triggered_event_ids.append(str(triggered_events[i]))
	var room_states_data: Dictionary = data.get("room_states", {})
	var room_ids: Array = room_states_data.keys()
	for i in range(room_ids.size()):
		var rid: String = str(room_ids[i])
		var rs_data: Dictionary = room_states_data[rid]
		var rs: RoomState = RoomState.new()
		rs.room_id = rid
		rs.visit_count = int(rs_data.get("visit_count", 0))
		rs.unique_encounter_cleared = bool(rs_data.get("unique_encounter_cleared", false))
		var interactable_ids: Array = rs_data.get("triggered_interactable_ids", [])
		for j in range(interactable_ids.size()):
			rs.triggered_interactable_ids.append(str(interactable_ids[j]))
		var rs_event_ids: Array = rs_data.get("triggered_event_ids", [])
		for j in range(rs_event_ids.size()):
			rs.triggered_event_ids.append(str(rs_event_ids[j]))
		state.room_states[rid] = rs
	return state
