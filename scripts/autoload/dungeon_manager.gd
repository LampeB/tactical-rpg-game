extends Node
## Manages all active dungeon states, tracks collected clues globally,
## evaluates unlock conditions, and provides serializable state for SaveManager.

const _UnlockCondition = preload("res://scripts/resources/dungeon/unlock_condition.gd")
const _ClueData = preload("res://scripts/resources/dungeon/clue_data.gd")
const _DungeonData = preload("res://scripts/resources/dungeon/dungeon_data.gd")
const _RoomData = preload("res://scripts/resources/dungeon/room_data.gd")
const _DungeonGenerator = preload("res://scripts/systems/dungeon/dungeon_generator.gd")

## Emitted when a clue is collected. Passes the full ClueData resource.
signal clue_collected(clue: Resource)
## Emitted when a dungeon's completion conditions are met.
signal dungeon_completed(dungeon_id: String)


## Runtime state for a single dungeon. Not a Resource — held in memory and serialized manually.
class DungeonState:
	var dungeon_id: String = ""
	var current_room_id: String = ""
	var explored_room_ids: Array[String] = []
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
var _generated_dungeons: Dictionary = {}  # dungeon_id (String) -> DungeonData (in-memory procedural)
## The live dungeon_world scene, which snapshots the run in progress for a
## save. Weak on purpose: once the scene is freed (dungeon left, game
## loaded) there is no run to save.
var _run_owner: WeakRef = null
## Run read from a save, waiting for the hub to reopen the dungeon.
var _pending_run: Dictionary = {}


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
	state.current_room_id = room_id
	if not room_id in state.explored_room_ids:
		state.explored_room_ids.append(room_id)
	EventBus.room_entered.emit(dungeon_id, room_id)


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
			GameManager.set_flag(cd.sets_story_flag, "true")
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


# === Grid Navigation ===

## Returns true if a secret room's unlock_condition passes, or the room is not secret.
func is_secret_room_unlocked(dungeon_id: String, room_id: String) -> bool:
	var dd: _DungeonData = _load_dungeon_data(dungeon_id) as _DungeonData
	if not dd:
		return false
	var room: _RoomData = _find_room(dd, room_id)
	if not room:
		return false
	if not room.is_secret:
		return true
	if not room.unlock_condition:
		return true
	var condition: _UnlockCondition = room.unlock_condition as _UnlockCondition
	if not condition:
		return true
	return check_condition(condition)


## Returns the room's connections dict filtered to directions whose neighbor is accessible
## (not secret, or secret with a satisfied unlock_condition).
func get_neighbors(dungeon_id: String, room_id: String) -> Dictionary:
	var dd: _DungeonData = _load_dungeon_data(dungeon_id) as _DungeonData
	if not dd:
		return {}
	var room: _RoomData = _find_room(dd, room_id)
	if not room:
		return {}
	var result: Dictionary = {}
	var dirs: Array = room.connections.keys()
	for i in range(dirs.size()):
		var dir: String = str(dirs[i])
		var neighbor_id: String = str(room.connections[dir])
		if is_secret_room_unlocked(dungeon_id, neighbor_id):
			result[dir] = neighbor_id
	return result


## Returns all room_ids the player can currently see: explored rooms plus their accessible
## neighbors (fog-of-war border). Secret rooms with unmet conditions are excluded.
func get_visible_rooms(dungeon_id: String) -> Array[String]:
	var state: DungeonState = get_or_create_state(dungeon_id)
	var visible: Dictionary = {}
	for i in range(state.explored_room_ids.size()):
		var explored_id: String = state.explored_room_ids[i]
		visible[explored_id] = true
		var neighbors: Dictionary = get_neighbors(dungeon_id, explored_id)
		var neighbor_ids: Array = neighbors.values()
		for j in range(neighbor_ids.size()):
			visible[str(neighbor_ids[j])] = true
	var result: Array[String] = []
	var keys: Array = visible.keys()
	for i in range(keys.size()):
		result.append(str(keys[i]))
	return result


## A* pathfinding through explored rooms. Returns an ordered list of room_ids from
## from_id to to_id, or an empty array if the destination is unreachable.
func find_path(dungeon_id: String, from_id: String, to_id: String) -> Array[String]:
	if from_id == to_id:
		return [from_id]
	var state: DungeonState = get_or_create_state(dungeon_id)
	var dd: _DungeonData = _load_dungeon_data(dungeon_id) as _DungeonData
	if not dd:
		return []
	var open_set: Array[String] = [from_id]
	var came_from: Dictionary = {}
	var g_score: Dictionary = {}
	var f_score: Dictionary = {}
	g_score[from_id] = 0
	f_score[from_id] = _heuristic(dd, from_id, to_id)
	while open_set.size() > 0:
		var current: String = open_set[0]
		for i in range(1, open_set.size()):
			var candidate: String = open_set[i]
			if f_score.get(candidate, 99999) < f_score.get(current, 99999):
				current = candidate
		if current == to_id:
			return _reconstruct_path(came_from, current)
		open_set.erase(current)
		var neighbors: Dictionary = get_neighbors(dungeon_id, current)
		var dirs: Array = neighbors.keys()
		for i in range(dirs.size()):
			var neighbor_id: String = str(neighbors[str(dirs[i])])
			if not neighbor_id in state.explored_room_ids and neighbor_id != to_id:
				continue
			var tentative_g: int = g_score.get(current, 99999) + 1
			if tentative_g < g_score.get(neighbor_id, 99999):
				came_from[neighbor_id] = current
				g_score[neighbor_id] = tentative_g
				f_score[neighbor_id] = tentative_g + _heuristic(dd, neighbor_id, to_id)
				if not neighbor_id in open_set:
					open_set.append(neighbor_id)
	return []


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


# === Dungeon run in progress (save / resume) ===

## dungeon_world registers itself while it shows a dungeon. `run_owner` must have
## snapshot_run() -> Dictionary.
func set_run_owner(run_owner: Object) -> void:
	_run_owner = weakref(run_owner) if run_owner else null


## Snapshot of the dungeon run in progress, or {} when no dungeon is open.
func snapshot_active_run() -> Dictionary:
	if _run_owner == null:
		return {}
	var run_owner: Object = _run_owner.get_ref()
	if run_owner == null or not run_owner.has_method("snapshot_run"):
		return {}
	return run_owner.snapshot_run()


## A loaded save carries this run; the hub reopens it (take_pending_run).
func set_pending_run(run: Dictionary) -> void:
	_pending_run = run.duplicate(true)


## Returns the run waiting to be resumed and forgets it ({} when none).
func take_pending_run() -> Dictionary:
	var run: Dictionary = _pending_run
	_pending_run = {}
	return run


## Makes the dungeon of a saved run available again: an authored dungeon is
## already on disk; a generated one is rebuilt from its recipe and
## registered under its run id. Returns false when the run cannot be rebuilt.
func restore_run_dungeon(run: Dictionary) -> bool:
	var dungeon_id: String = str(run.get("dungeon_id", ""))
	if dungeon_id.is_empty():
		return false
	var gen: Dictionary = run.get("generator", {})
	if gen.is_empty():
		return ResourceLoader.exists("res://data/dungeons/%s.tres" % dungeon_id)
	var dd: Resource = _DungeonGenerator.generate(str(gen.get("template", "")), dungeon_id,
		int(gen.get("seed", 0)), str(gen.get("boss", "")))
	if dd == null:
		return false
	register_generated_dungeon(dd)
	return true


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


# === Procedural Dungeon Cache ===

## Returns DungeonData for dungeon_id, checking the in-memory cache before the filesystem.
func get_dungeon_data(dungeon_id: String) -> Resource:
	return _load_dungeon_data(dungeon_id)


## Register an in-memory DungeonData created by DungeonGenerator. Must be called before enter_dungeon().
func register_generated_dungeon(dungeon_data: Resource) -> void:
	var dd: _DungeonData = dungeon_data as _DungeonData
	if not dd or dd.id.is_empty():
		DebugLogger.log_error("register_generated_dungeon: invalid or missing id", "DungeonManager")
		return
	_generated_dungeons[dd.id] = dungeon_data
	DebugLogger.log_info("Registered generated dungeon: %s" % dd.id, "DungeonManager")


## Returns true when every COMBAT room in the dungeon has been cleared this session.
func are_all_combat_rooms_cleared(dungeon_id: String) -> bool:
	var dd: _DungeonData = _load_dungeon_data(dungeon_id) as _DungeonData
	if not dd:
		return false
	var state: DungeonState = get_or_create_state(dungeon_id)
	for i in range(dd.rooms.size()):
		var room: _RoomData = dd.rooms[i] as _RoomData
		if not room or room.room_type != Enums.RoomType.COMBAT:
			continue
		var rs: RoomState = state.room_states.get(room.id, null) as RoomState
		if not rs or not rs.combat_cleared:
			return false
	return true


# === Private Helpers ===

func _find_room(dd: _DungeonData, room_id: String) -> _RoomData:
	for i in range(dd.rooms.size()):
		var room: _RoomData = dd.rooms[i] as _RoomData
		if room and room.id == room_id:
			return room
	return null


func _heuristic(dd: _DungeonData, from_id: String, to_id: String) -> int:
	var from_room: _RoomData = _find_room(dd, from_id)
	var to_room: _RoomData = _find_room(dd, to_id)
	if not from_room or not to_room:
		return 0
	var diff: Vector2i = (to_room.grid_position - from_room.grid_position).abs()
	return diff.x + diff.y


func _reconstruct_path(came_from: Dictionary, current: String) -> Array[String]:
	var path: Array[String] = []
	var node: String = current
	while true:
		path.append(node)
		if not came_from.has(node):
			break
		node = str(came_from[node])
	path.reverse()
	return path


func _load_dungeon_data(dungeon_id: String) -> Resource:
	if _generated_dungeons.has(dungeon_id):
		return _generated_dungeons[dungeon_id]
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
		"current_room_id": state.current_room_id,
		"explored_room_ids": state.explored_room_ids.duplicate(),
		"triggered_event_ids": state.triggered_event_ids.duplicate(),
		"room_states": room_states_dict,
		"is_complete": state.is_complete,
	}


func _deserialize_dungeon_state(dungeon_id: String, data: Dictionary) -> DungeonState:
	var state: DungeonState = DungeonState.new()
	state.dungeon_id = dungeon_id
	state.current_room_id = str(data.get("current_room_id", ""))
	state.is_complete = bool(data.get("is_complete", false))
	var explored_rooms: Array = data.get("explored_room_ids", [])
	for i in range(explored_rooms.size()):
		state.explored_room_ids.append(str(explored_rooms[i]))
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
