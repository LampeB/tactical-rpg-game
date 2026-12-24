extends Node3D
## The double door between two dungeon rooms (docs/dungeon-world-system.md, "Doors").
## Shut until the party opens it, then open for the whole run. dungeon_world owns one per
## connection and stands it on the line the two rooms share, so both see the same leaves.

const _RoomInstance = preload("res://scenes/dungeon_world/room_instance.gd")

const LEAF_PIECE := "door_leaf"
## A leaf turns a little less than a quarter circle, so it does not run along the frame.
const OPEN_ANGLE := deg_to_rad(86.0)
const OPEN_TIME  := 0.7

## The rooms on each side.
var room_ids: PackedStringArray = PackedStringArray()

## 0 shut, 1 or -1 open toward the door's own -Z or +Z.
var _swing:    int           = 0
var _hinges:   Array[Node3D] = []
var _collider: CollisionShape3D = null
var _tween:    Tween         = null


func setup(room_a: String, room_b: String) -> void:
	room_ids = PackedStringArray([room_a, room_b])
	for side in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.position.x = side * _RoomInstance.DOOR_WIDTH / 2.0
		add_child(hinge)
		_hinges.append(hinge)
		var leaf := MeshInstance3D.new()
		leaf.mesh = _RoomInstance.kit_mesh(LEAF_PIECE)
		leaf.position.x = -side * _RoomInstance.DOOR_WIDTH / 4.0
		leaf.rotation.y = 0.0 if side < 0.0 else PI  # its hinge is its -X edge
		hinge.add_child(leaf)
	var body := StaticBody3D.new()
	body.input_ray_pickable = false
	var box := BoxShape3D.new()
	box.size = Vector3(_RoomInstance.DOOR_WIDTH, _RoomInstance.DOOR_HEIGHT, _RoomInstance.WALL_THICK)
	_collider = CollisionShape3D.new()
	_collider.shape = box
	_collider.position.y = _RoomInstance.DOOR_HEIGHT / 2.0
	body.add_child(_collider)
	add_child(body)


## Same key whichever side asks.
static func key_of(room_a: String, room_b: String) -> String:
	return "%s|%s" % [room_a, room_b] if room_a < room_b else "%s|%s" % [room_b, room_a]


func is_open() -> bool:
	return _swing != 0


func get_swing() -> int:
	return _swing


func get_other_room(room_id: String) -> String:
	return room_ids[1] if room_ids[0] == room_id else room_ids[0]


## The leaves swing away from whoever stands at `from` (world space).
func open_from(from: Vector3) -> void:
	open(1 if to_local(from).z > 0.0 else -1)


func open(swing: int, animated: bool = true) -> void:
	_swing = 1 if swing > 0 else -1
	_collider.set_deferred("disabled", true)
	_turn_leaves(_swing * OPEN_ANGLE, animated)


## Draws an open door as shut (a fight closes the room) without closing it.
func show_shut(shut: bool) -> void:
	_turn_leaves(0.0 if shut else _swing * OPEN_ANGLE, false)


func _turn_leaves(angle: float, animated: bool) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	if not animated or not is_inside_tree():
		_hinges[0].rotation.y = angle
		_hinges[1].rotation.y = -angle
		return
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(_hinges[0], "rotation:y", angle, OPEN_TIME)
	_tween.tween_property(_hinges[1], "rotation:y", -angle, OPEN_TIME)
