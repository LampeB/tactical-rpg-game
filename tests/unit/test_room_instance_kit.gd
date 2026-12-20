extends GutTest
## RoomInstance draws its rooms with VoxelGen kit pieces (one MultiMesh per
## piece type) and keeps box collision for floors and walls.

const RoomInstanceScene = preload("res://scenes/dungeon_world/room_instance.tscn")


func _room(room_type: int, footprint: Vector2i, doors: Array) -> Node3D:
	var rd := RoomData.new()
	rd.id = "kit_room"
	rd.room_type = room_type
	rd.footprint = footprint
	var inst: Node3D = RoomInstanceScene.instantiate()
	add_child_autofree(inst)
	inst.setup(rd, doors)
	return inst


func _count(inst: Node3D, piece: String) -> int:
	var mmi: MultiMeshInstance3D = inst.get_node_or_null("Kit_" + piece) as MultiMeshInstance3D
	return mmi.multimesh.instance_count if mmi else 0


func test_closed_room_has_full_floor_and_walls() -> void:
	var inst: Node3D = _room(Enums.RoomType.JUNCTION, Vector2i.ONE, [])
	var per_edge: int = int(inst.ROOM_SIZE / inst.KIT_STEP)
	assert_eq(_count(inst, "floor_tile"), per_edge * per_edge)
	assert_eq(_count(inst, "wall_segment"), 4 * per_edge)
	assert_eq(_count(inst, "pillar"), 4, "one pillar per outer corner")
	assert_eq(_count(inst, "torch"), 8, "two torches per edge")


func test_door_leaves_a_gap_framed_by_pillars() -> void:
	var inst: Node3D = _room(Enums.RoomType.JUNCTION, Vector2i.ONE, [{"side": "N", "offset": 0}])
	var per_edge: int = int(inst.ROOM_SIZE / inst.KIT_STEP)
	var door_slots: int = int(inst.DOOR_WIDTH / inst.KIT_STEP)
	assert_eq(_count(inst, "wall_segment"), 4 * per_edge - door_slots)
	assert_eq(_count(inst, "pillar"), 4 + 2)


func test_large_room_tiles_every_cell() -> void:
	var inst: Node3D = _room(Enums.RoomType.COMBAT, Vector2i(2, 1), [])
	var per_edge: int = int(inst.ROOM_SIZE / inst.KIT_STEP)
	assert_eq(_count(inst, "floor_tile"), 2 * per_edge * per_edge)
	assert_eq(_count(inst, "wall_segment"), 6 * per_edge, "2x1 room has 6 cell edges")


func test_vault_uses_voxelgen_chest() -> void:
	var inst: Node3D = _room(Enums.RoomType.VAULT, Vector2i.ONE, [])
	var found: bool = false
	for child in inst.get_children():
		if child.find_child("lock", true, false) != null:  # chest_v2 has a lock part
			found = true
	assert_true(found, "vault room should hold the VoxelGen chest")
	assert_true(inst.has_interactable())


func test_floor_and_walls_keep_collision() -> void:
	var inst: Node3D = _room(Enums.RoomType.JUNCTION, Vector2i.ONE, [{"side": "E", "offset": 0}])
	var body: StaticBody3D = inst._body
	# floor + 3 closed walls + 2 halves of the door wall
	assert_eq(body.get_child_count(), 1 + 3 + 2)
