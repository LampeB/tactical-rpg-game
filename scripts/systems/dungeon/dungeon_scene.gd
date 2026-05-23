extends Node
## Root controller for a dungeon visit. Initialises the grid map UI and
## handles room navigation requests from DungeonMapUI.

const _DungeonData := preload("res://scripts/resources/dungeon/dungeon_data.gd")
const _RoomData := preload("res://scripts/resources/dungeon/room_data.gd")

@onready var _map_ui: Control = $DungeonHUD/DungeonMapUI
@onready var _room_panel: PanelContainer = $DungeonHUD/RoomPanel
@onready var _room_title: Label = $DungeonHUD/RoomPanel/Margin/VBox/RoomTitle
@onready var _room_desc: Label = $DungeonHUD/RoomPanel/Margin/VBox/RoomDescription
@onready var _confirm_btn: Button = $DungeonHUD/RoomPanel/Margin/VBox/ButtonRow/ConfirmButton
@onready var _cancel_btn: Button = $DungeonHUD/RoomPanel/Margin/VBox/ButtonRow/CancelButton

var _dungeon_id: String = ""
var _dungeon_data: _DungeonData = null
var _navigating: bool = false
## Callables set before showing the panel; drive what each button does.
var _on_panel_confirm: Callable = Callable()
var _on_panel_cancel: Callable = Callable()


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
			var desc: String = room.first_visit_description \
				if not room.first_visit_description.is_empty() \
				else "Nothing of interest here."
			_on_panel_confirm = Callable()
			_on_panel_cancel = Callable()
			_show_panel(room.display_name, desc, "Continue", "")
		Enums.RoomType.COMBAT, Enums.RoomType.BOSS:
			DebugLogger.log_info("Combat room: %s — Phase 9" % room_id, "DungeonScene")


func _show_panel(title: String, desc: String, confirm_text: String, cancel_text: String) -> void:
	_room_title.text = title
	_room_desc.text = desc
	_cancel_btn.visible = not cancel_text.is_empty()
	_cancel_btn.text = cancel_text
	_confirm_btn.text = confirm_text
	_room_panel.visible = true
	_map_ui.set_input_locked(true)
