extends Node3D
## Root controller for a dungeon visit. Swaps room/hallway sections in and out
## of SectionContainer as the player navigates, and delegates camera movement.

const _DungeonData := preload("res://scripts/resources/dungeon/dungeon_data.gd")
const _RoomData := preload("res://scripts/resources/dungeon/room_data.gd")

## Set in the .tscn to a room scene for standalone F6 testing (leave empty in production).
@export_file("*.tscn") var standalone_test_room: String = ""

@onready var _camera: Camera3D = $DungeonCamera
@onready var _section_container: Node3D = $SectionContainer

var _dungeon_id: String = ""


func _ready() -> void:
	if not standalone_test_room.is_empty():
		load_section(standalone_test_room)


func receive_data(data: Dictionary) -> void:
	_dungeon_id = str(data.get("dungeon_id", ""))
	if _dungeon_id.is_empty():
		DebugLogger.log_error("No dungeon_id in receive_data", "DungeonScene")
		return
	DungeonManager.enter_dungeon(_dungeon_id)
	var data_path: String = "res://data/dungeons/" + _dungeon_id + ".tres"
	if not ResourceLoader.exists(data_path):
		DebugLogger.log_error("DungeonData not found: %s" % data_path, "DungeonScene")
		return
	var raw: Resource = load(data_path)
	var dd: _DungeonData = raw as _DungeonData
	if not dd:
		DebugLogger.log_error("Resource is not DungeonData: %s" % data_path, "DungeonScene")
		return
	var entry_scene: String = _find_entry_scene(dd)
	if entry_scene.is_empty():
		DebugLogger.log_error("Entry room scene not found for dungeon '%s'" % _dungeon_id, "DungeonScene")
		return
	load_section(entry_scene)


func _find_entry_scene(dd: _DungeonData) -> String:
	var entry_id: String = dd.entry_room_id
	for i in range(dd.rooms.size()):
		var room: _RoomData = dd.rooms[i] as _RoomData
		if room and room.id == entry_id:
			return room.scene_path
	return ""


func load_section(scene_path: String) -> void:
	for i in range(_section_container.get_child_count()):
		_section_container.get_child(i).queue_free()
	if not ResourceLoader.exists(scene_path):
		DebugLogger.log_error("Section scene not found: %s" % scene_path, "DungeonScene")
		return
	var packed: PackedScene = load(scene_path) as PackedScene
	if not packed:
		DebugLogger.log_error("Failed to load packed scene: %s" % scene_path, "DungeonScene")
		return
	var section: Node3D = packed.instantiate() as Node3D
	if not section:
		DebugLogger.log_error("Section root is not Node3D: %s" % scene_path, "DungeonScene")
		return
	_section_container.add_child(section)
	_camera.move_to_section_anchor(section)
	DebugLogger.log_info("Loaded section: %s" % scene_path, "DungeonScene")
