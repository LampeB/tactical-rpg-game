extends Node
## Autoload DebugMenu: F1 opens the debug window (debug_window.gd) over the village,
## a dungeon or a menu, when "Developer tools" is on in the settings.

const _DebugWindow := preload("res://scenes/debug/debug_window.gd")

var _window: Window = null  ## built the first time it opens
var _was_paused: bool = false
var _mouse_before: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _is_fighting: bool = false
var _fight_scene_id: int = 0  ## a fight left without an end stops with its scene


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.combat_started.connect(_on_combat_started)
	EventBus.combat_ended.connect(func(_victory: bool, _defeated: Array) -> void: _is_fighting = false)


## Not in a fight (it has already read the backpacks), nor with an item in hand.
func can_open() -> bool:
	return DisplayManager.debug_mode and GameManager.is_game_started and GameManager.party != null \
		and not is_open() and not _is_in_fight() and not SceneManager.is_transitioning() \
		and not TutorialManager.is_showing() and Input.get_mouse_button_mask() == 0


func is_open() -> bool:
	return _window != null and _window.visible


func open() -> void:
	if _window == null:
		_window = _DebugWindow.new()
		_window.visible = false
		add_child(_window)
		_window.close_requested.connect(close)
	_was_paused = get_tree().paused
	_mouse_before = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_window.open()


func close() -> void:
	if not is_open():
		return
	_window.hide()
	get_tree().paused = _was_paused
	Input.mouse_mode = _mouse_before


func _input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key and key.keycode == KEY_F1 and key.pressed and not key.echo and can_open():
		get_viewport().set_input_as_handled()
		open()


func _on_combat_started(_encounter: Resource) -> void:
	_is_fighting = true
	_fight_scene_id = _get_scene_id()


func _is_in_fight() -> bool:
	return _is_fighting and _fight_scene_id == _get_scene_id()


func _get_scene_id() -> int:
	var scene: Node = get_tree().current_scene
	return scene.get_instance_id() if scene else 0
