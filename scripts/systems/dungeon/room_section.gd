extends Node3D
## Base script for room scenes in the dungeon. Scans child Area3D nodes named
## Exit_[hallway_id] and connects their click events to dungeon_scene.traverse_hallway().

var _dungeon_scene: Node = null


func setup(dungeon_scene_node: Node) -> void:
	_dungeon_scene = dungeon_scene_node
	_register_exits()


func _register_exits() -> void:
	for i in range(get_child_count()):
		var child: Node = get_child(i)
		if child is Area3D and child.name.begins_with("Exit_"):
			var hallway_id: String = child.name.substr(5)
			var area: Area3D = child as Area3D
			area.input_event.connect(_on_exit_input_event.bind(hallway_id))


func _on_exit_input_event(_camera: Node, event: InputEvent, _pos: Vector3, _normal: Vector3, _shape_idx: int, hallway_id: String) -> void:
	if not event is InputEventMouseButton:
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		if _dungeon_scene and _dungeon_scene.has_method("traverse_hallway"):
			_dungeon_scene.traverse_hallway(hallway_id)
