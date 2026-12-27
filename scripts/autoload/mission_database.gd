extends Node
## Autoload that loads and indexes all MissionData resources at startup.
## Access missions by ID: MissionDatabase.get_mission("mission_easy_01")

const _Loader = preload("res://scripts/utils/resource_loader_helper.gd")

var _missions: Dictionary = {}  # id -> MissionData

const MISSION_DIR := "res://data/missions/"


func _ready() -> void:
	_load_all_missions()
	DebugLogger.log_info("Loaded %d missions" % _missions.size(), "MissionDatabase")


func _load_all_missions() -> void:
	_missions = _Loader.load_dir(MISSION_DIR, "MissionDatabase")


func get_mission(id: String) -> MissionData:
	if _missions.has(id):
		return _missions[id]
	DebugLogger.log_warn("Mission not found: %s" % id, "MissionDatabase")
	return null


func get_all() -> Array:
	return _missions.values()


## Missions that can be started: unlocked and not completed yet.
## Unlocks read GameManager.completed_missions; pass that same list.
func get_available(completed_ids: Array[String]) -> Array:
	var result: Array = []
	var all_missions: Array = _missions.values()
	for i: int in range(all_missions.size()):
		var mission: MissionData = all_missions[i]
		if not completed_ids.has(mission.id) and is_unlocked(mission):
			result.append(mission)
	return result


## True when every required mission is completed and every unlock condition
## passes (docs/hub-and-missions.md, "Unlock conditions"). A completed
## mission stays unlocked, so it can always be replayed.
func is_unlocked(mission: MissionData) -> bool:
	if GameManager.is_mission_complete(mission.id):
		return true
	return get_missing_requirements(mission).is_empty() \
		and DungeonManager.check_all_conditions(mission.unlock_conditions)


## Display names of the required missions not completed yet (the id when the
## mission is unknown), for the departure table's "Locked" line.
func get_missing_requirements(mission: MissionData) -> Array[String]:
	return get_missing_missions(mission.required_missions)


## Display names of those of `ids` not completed yet.
func get_missing_missions(ids: Array[String]) -> Array[String]:
	var missing: Array[String] = []
	for i in range(ids.size()):
		var req_id: String = ids[i]
		if GameManager.is_mission_complete(req_id):
			continue
		var req: MissionData = _missions.get(req_id)
		missing.append(req.display_name if req else req_id)
	return missing


## Text for a locked mission: what is still missing.
func get_lock_reason(mission: MissionData) -> String:
	var missing: Array[String] = get_missing_requirements(mission)
	if not missing.is_empty():
		return "Complete first: %s" % ", ".join(missing)
	if not DungeonManager.check_all_conditions(mission.unlock_conditions):
		return "Not available yet"
	return ""


func has_mission(id: String) -> bool:
	return _missions.has(id)


func reload() -> void:
	_missions.clear()
	_load_all_missions()
	DebugLogger.log_info("Reloaded %d missions" % _missions.size(), "MissionDatabase")
