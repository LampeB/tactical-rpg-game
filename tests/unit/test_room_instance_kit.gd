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
	assert_not_null(mmi, "Kit_%s should exist" % piece)
	return mmi.multimesh.instance_count if mmi else 0


func test_closed_room_has_full_floor_and_walls() -> void:
	var inst: Node3D = _room(Enums.RoomType.JUNCTION, Vector2i.ONE, [])
	var per_edge: int = int(inst.ROOM_SIZE / inst.KIT_STEP)
	assert_eq(_count(inst, "floor_tile"), per_edge * per_edge)
	assert_eq(_count(inst, "wall_segment"), 4 * per_edge)
	assert_eq(_count(inst, "pillar"), 4, "one pillar per outer corner")
	assert_eq(_count(inst, "torch"), 8, "two torches per edge")
	var lights: int = 0
	for child in inst.get_children():
		if child is OmniLight3D:
			lights += 1
	assert_eq(lights, 4 + 1, "one torch light per edge plus the ceiling light")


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


func test_neighbour_rooms_do_not_overlap_their_walls() -> void:
	# Room B sits east of room A; A's E edge and B's W edge are the same line.
	var a: Node3D = _room(Enums.RoomType.JUNCTION, Vector2i.ONE, [])
	var b: Node3D = _room(Enums.RoomType.JUNCTION, Vector2i.ONE, [])
	b.position = Vector3(a.ROOM_SIZE, 0, 0)
	var seen: Dictionary = {}
	for room in [a, b]:
		var xforms: Array = room._kit_batches["wall_segment"]
		for i in range(xforms.size()):
			var origin: Vector3 = (room as Node3D).position + (xforms[i] as Transform3D).origin
			var key: String = "%.2f,%.2f" % [origin.x, origin.z]
			assert_false(seen.has(key), "two wall segments drawn at %s" % key)
			seen[key] = true


func test_cache_uses_voxelgen_chests_and_barrels() -> void:
	var inst: Node3D = _room(Enums.RoomType.CACHE, Vector2i.ONE, [])
	var barrels: int = 0
	var chests: int = 0
	for child in inst.get_children():
		if child.find_child("barrel", true, false) != null:
			barrels += 1
		if child.find_child("lid", true, false) != null:
			chests += 1
	assert_eq(barrels, 2)
	assert_eq(chests, 2)
	assert_true(inst.has_interactable())
