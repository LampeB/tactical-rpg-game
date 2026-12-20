extends GutTest
## Unit tests for RoomInstance's door lock/unlock mechanism (Atalake-style
## sealed rooms: is_secret + unlock_condition). Verifies the barrier toggle
## is idempotent and that get_door_specs() reports what setup() built with,
## without asserting on exact 3D geometry (covered by manual playtesting).

const RoomInstanceScene = preload("res://scenes/dungeon_world/room_instance.tscn")


func _make_room_instance() -> Node3D:
	var rd := RoomData.new()
	rd.id = "sealed"
	rd.room_type = Enums.RoomType.EVENT
	rd.connections = {"W": "hall"}
	var inst: Node3D = RoomInstanceScene.instantiate()
	add_child_autofree(inst)
	inst.setup(rd, [{"side": "W", "offset": 0}])
	return inst


func test_get_door_specs_reflects_setup() -> void:
	var inst: Node3D = _make_room_instance()
	var specs: Array = inst.get_door_specs()
	assert_eq(specs.size(), 1)
	assert_eq(str(specs[0].get("side")), "W")
	assert_eq(int(specs[0].get("offset")), 0)


func test_lock_door_then_unlock_door_is_clean() -> void:
	var inst: Node3D = _make_room_instance()
	inst.lock_door("W", 0)
	assert_eq(inst._door_barriers.size(), 1, "locking must add exactly one barrier")
	inst.unlock_door("W", 0)
	assert_eq(inst._door_barriers.size(), 0, "unlocking must remove the barrier")


func test_lock_door_is_idempotent() -> void:
	var inst: Node3D = _make_room_instance()
	inst.lock_door("W", 0)
	inst.lock_door("W", 0)
	assert_eq(inst._door_barriers.size(), 1, "locking twice must not stack barriers")


func test_unlock_door_without_lock_is_a_safe_no_op() -> void:
	var inst: Node3D = _make_room_instance()
	inst.unlock_door("W", 0)
	assert_eq(inst._door_barriers.size(), 0)
