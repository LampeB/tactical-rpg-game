extends Node
## Root controller for a dungeon visit. Initialises the grid map UI and
## handles room navigation requests from DungeonMapUI.

const _DungeonData := preload("res://scripts/resources/dungeon/dungeon_data.gd")
const _RoomData := preload("res://scripts/resources/dungeon/room_data.gd")

@onready var _map_ui: Control = $DungeonHUD/DungeonMapUI

var _dungeon_id: String = ""
var _dungeon_data: _DungeonData = null
var _navigating: bool = false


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


func _enter_room(room_id: String) -> void:
	DungeonManager.mark_room_visited(_dungeon_id, room_id)


func _on_room_entered(room_id: String) -> void:
	var room: _RoomData = DungeonManager._find_room(_dungeon_data, room_id)
	if not room:
		return
	match room.room_type:
		Enums.RoomType.EXIT:
			SceneManager.pop_scene()
		Enums.RoomType.COMBAT, Enums.RoomType.BOSS:
			DebugLogger.log_info("Combat room: %s — Phase 9" % room_id, "DungeonScene")
		Enums.RoomType.EVENT:
			DebugLogger.log_info("Event room: %s — Phase 10" % room_id, "DungeonScene")
