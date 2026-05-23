extends Node
## Root controller for a dungeon visit. Initialises the grid map UI and
## handles room navigation requests from DungeonMapUI.

const _DungeonData := preload("res://scripts/resources/dungeon/dungeon_data.gd")

@onready var _map_ui: Control = $DungeonHUD/DungeonMapUI

var _dungeon_id: String = ""
var _dungeon_data: _DungeonData = null


func receive_data(data: Dictionary) -> void:
	_dungeon_id = str(data.get("dungeon_id", ""))
	if _dungeon_id.is_empty():
		DebugLogger.log_error("No dungeon_id in receive_data", "DungeonScene")
		return
	var data_path: String = "res://data/dungeons/" + _dungeon_id + ".tres"
	if not ResourceLoader.exists(data_path):
		DebugLogger.log_error("DungeonData not found: %s" % data_path, "DungeonScene")
		return
	var raw: Resource = load(data_path)
	_dungeon_data = raw as _DungeonData
	if not _dungeon_data:
		DebugLogger.log_error("Resource is not DungeonData: %s" % data_path, "DungeonScene")
		return
	DungeonManager.enter_dungeon(_dungeon_id)
	_enter_room(_dungeon_data.entry_room_id)
	_map_ui.setup(_dungeon_id, _dungeon_data)
	DebugLogger.log_info("Dungeon loaded: %s" % _dungeon_id, "DungeonScene")


func navigate_to_room(room_id: String) -> void:
	if _dungeon_id.is_empty() or not _dungeon_data:
		return
	var path: Array[String] = DungeonManager.find_path(_dungeon_id, DungeonManager.get_or_create_state(_dungeon_id).current_room_id, room_id)
	if path.is_empty():
		return
	for i in range(path.size()):
		_enter_room(path[i])
	_map_ui.refresh()


func _enter_room(room_id: String) -> void:
	DungeonManager.mark_room_visited(_dungeon_id, room_id)
