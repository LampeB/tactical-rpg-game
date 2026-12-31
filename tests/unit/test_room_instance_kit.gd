extends GutTest
## RoomInstance draws its rooms with VoxelGen kit pieces (one MultiMesh per
## piece type) and keeps box collision for floors and walls.

const RoomInstanceScene = preload("res://scenes/dungeon_world/room_instance.tscn")
const RoomInstance = preload("res://scenes/dungeon_world/room_instance.gd")
const DungeonPlayer = preload("res://scenes/dungeon_world/dungeon_player.gd")
const DungeonCombatBridge = preload("res://scenes/dungeon_world/dungeon_combat_bridge.gd")
## Deepest kit piece from the room edge: the torch tip (row inset 0.5 m +
## torch offset 0.11 m + half its depth, measured from torch.glb).
const VISUAL_DEPTH := 0.64
## First-person camera near plane (dungeon_world.gd).
const CAMERA_NEAR := 0.05


func _room(room_type: int, footprint: Vector2i, doors: Array) -> Node3D:
	var rd := RoomData.new()
	rd.id = "kit_room"
	rd.room_type = room_type
	rd.footprint = footprint
	var inst: Node3D = RoomInstanceScene.instantiate()
	add_child_autofree(inst)
	inst.setup(rd, doors)
	return inst


## Instances drawn of a piece, or of one of its files only.
func _count(inst: Node3D, piece: String, only: String = "") -> int:
	var drawn: int = 0
	for holder in inst.get_children():
		for file in StonePattern.files(piece):
			if only != "" and file != only:
				continue
			var mmi: Node = holder.get_node_or_null(file)
			if mmi is MultiMeshInstance3D:
				drawn += (mmi as MultiMeshInstance3D).multimesh.instance_count
	assert_gt(drawn, 0, "%s should be drawn" % piece)
	return drawn


func test_closed_room_has_full_floor_and_walls() -> void:
	var inst: Node3D = _room(Enums.RoomType.JUNCTION, Vector2i.ONE, [])
	var per_edge: int = int(inst.ROOM_SIZE / inst.KIT_STEP)
	assert_eq(_count(inst, "floor_tile"), per_edge * per_edge)
	assert_eq(_count(inst, "ceiling_tile"), per_edge * per_edge, "the room is closed above")
	assert_eq(_count(inst, "chandelier"), 1)
	assert_eq(_count(inst, "wall_segment"), 4 * per_edge)
	assert_eq(_count(inst, "wall_upper"), 4 * per_edge, "a second storey on every wall")
	assert_eq(_count(inst, "pillar"), 4, "one pillar per outer corner")
	assert_eq(_count(inst, "pillar_top"), 4)
	assert_eq(_count(inst, "torch"), 8, "two torches per edge")
	var lights: int = 0
	for child in inst.get_children():
		if child is OmniLight3D:
			lights += 1
	assert_eq(lights, 8 + 1, "one light per torch plus the chandelier")


func test_stones_follow_the_place_of_the_room() -> void:
	# 16 m is not a whole number of loops: a room further on starts elsewhere in the pattern
	var rd := RoomData.new()
	rd.id = "far_room"
	rd.room_type = Enums.RoomType.JUNCTION
	rd.footprint = Vector2i.ONE
	var inst: Node3D = RoomInstanceScene.instantiate()
	inst.position = Vector3(inst.ROOM_SIZE, 0.0, 0.0)
	add_child_autofree(inst)
	inst.setup(rd, [])
	# instance places cannot be read back headless, so compare how many each file draws
	for piece in ["floor_tile", "ceiling_tile"]:
		var expected: Dictionary = {}
		for at: Transform3D in inst.kit_transforms(piece):
			assert_true(at.basis.is_equal_approx(Basis.IDENTITY), "%s is never turned" % piece)
			var file: String = StonePattern.piece_at(piece, at.translated(inst.position))
			expected[file] = int(expected.get(file, 0)) + 1
		for file in StonePattern.files(piece):
			assert_eq(_count(inst, piece, file), expected[file], file)


func test_level_stones_are_at_the_walking_height() -> void:
	var inst: Node3D = _room(Enums.RoomType.JUNCTION, Vector2i.ONE, [])
	var at: Transform3D = inst.kit_transforms("floor_tile")[0]
	var top: float = -INF    # some pieces have no stone that sticks out
	for file in StonePattern.files("floor_tile"):
		top = maxf(top, at.origin.y + RoomInstance.kit_mesh(file).get_aabb().end.y)
	assert_almost_eq(top - StonePattern.RELIEF, DungeonCombatBridge.FLOOR_TOP, 0.001)


func test_door_leaves_a_gap_framed_by_pillars() -> void:
	var inst: Node3D = _room(Enums.RoomType.JUNCTION, Vector2i.ONE, [{"side": "N", "offset": 0}])
	var per_edge: int = int(inst.ROOM_SIZE / inst.KIT_STEP)
	var door_slots: int = int(inst.DOOR_WIDTH / inst.KIT_STEP)
	assert_eq(_count(inst, "wall_segment"), 4 * per_edge - door_slots)
	assert_eq(_count(inst, "wall_upper"), 4 * per_edge, "the wall is closed over the door")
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
	# floor + ceiling + 3 closed walls + 2 halves of the door wall and the part above
	assert_eq(body.get_child_count(), 2 + 3 + 3)


func test_neighbour_rooms_do_not_overlap_their_walls() -> void:
	# Room B sits east of room A; A's E edge and B's W edge are the same line.
	var a: Node3D = _room(Enums.RoomType.JUNCTION, Vector2i.ONE, [])
	var b: Node3D = _room(Enums.RoomType.JUNCTION, Vector2i.ONE, [])
	b.position = Vector3(a.ROOM_SIZE, 0, 0)
	var seen: Dictionary = {}
	for room in [a, b]:
		var xforms: Array = room.kit_transforms("wall_segment")
		for i in range(xforms.size()):
			var origin: Vector3 = (room as Node3D).position + (xforms[i] as Transform3D).origin
			var key: String = "%.2f,%.2f" % [origin.x, origin.z]
			assert_false(seen.has(key), "two wall segments drawn at %s" % key)
			seen[key] = true


func test_wall_collision_keeps_the_camera_out_of_the_kit() -> void:
	# The camera sits on the capsule axis, so it stops CAP_R in front of the
	# collision face. That must stay in front of every kit mesh.
	var inst: Node3D = _room(Enums.RoomType.JUNCTION, Vector2i.ONE, [{"side": "E", "offset": 0}])
	var half: float = inst.ROOM_SIZE / 2.0
	var walls: int = 0
	for col in inst._body.get_children():
		var box: BoxShape3D = (col as CollisionShape3D).shape as BoxShape3D
		var p: Vector3 = (col as CollisionShape3D).position
		var inner: float
		if box.size.z < box.size.x and box.size.z < 1.0:
			inner = half - absf(p.z) + box.size.z / 2.0
		elif box.size.x < 1.0:
			inner = half - absf(p.x) + box.size.x / 2.0
		else:
			continue  # floor
		walls += 1
		assert_true(inner + DungeonPlayer.CAP_R >= VISUAL_DEPTH + CAMERA_NEAR,
			"wall collision face %.2f m from the edge lets the camera into the wall" % inner)
	assert_eq(walls, 6)


func test_shared_doorway_pillars_do_not_share_faces() -> void:
	# Room B sits east of room A with a shared doorway; their door pillars
	# must sit at different positions along the edge.
	var a: Node3D = _room(Enums.RoomType.JUNCTION, Vector2i.ONE, [{"side": "E", "offset": 0}])
	var b: Node3D = _room(Enums.RoomType.JUNCTION, Vector2i.ONE, [{"side": "W", "offset": 0}])
	b.position = Vector3(a.ROOM_SIZE, 0, 0)
	# only the pillars along the shared edge (A's east side, B's west side)
	var half: float = a.ROOM_SIZE / 2.0
	var along_a: Array = []
	for x in a.kit_transforms("pillar"):
		var o: Vector3 = (x as Transform3D).origin
		if o.x > half - 1.0:
			along_a.append(snappedf(o.z, 0.001))
	var checked: int = 0
	for x in b.kit_transforms("pillar"):
		var o: Vector3 = (x as Transform3D).origin
		if o.x < -half + 1.0:
			checked += 1
			var z: float = snappedf(o.z, 0.001)
			assert_false(along_a.has(z), "pillars of both rooms share the plane z=%.3f" % z)
	assert_eq(checked, 4, "2 corner + 2 door pillars on B's west edge")


func test_cache_uses_voxelgen_chests_and_barrels() -> void:
	var inst: Node3D = _room(Enums.RoomType.CACHE, Vector2i.ONE, [])
	var barrels: int = 0
	var chests: int = 0
	for child in inst.get_children():
		if str(child.name).begins_with("Kit_"):
			continue  # the walls and what stands along them (RoomDressing)
		if child.find_child("barrel", true, false) != null:
			barrels += 1
		if child.find_child("lid", true, false) != null:
			chests += 1
	assert_eq(barrels, 2)
	assert_eq(chests, 2)
	assert_true(inst.has_interactable())


func test_special_rooms_use_voxelgen_props() -> void:
	# Each special room holds its VoxelGen prop (a glb scene) and no code-built mesh.
	var props := {
		Enums.RoomType.EVENT: "lectern", Enums.RoomType.SHOP: "counter",
		Enums.RoomType.REST: "bedroll", Enums.RoomType.CURE: "basin",
		Enums.RoomType.SHRINE: "altar", Enums.RoomType.ITEM_DEAL: "item_table",
		Enums.RoomType.CHALLENGE: "banner", Enums.RoomType.PASSAGE: "rune_disc",
		Enums.RoomType.NPC: "campfire",
	}
	for room_type in props:
		var piece: String = props[room_type]
		assert_true(ResourceLoader.exists(_kit_path(piece)), "missing kit prop %s" % piece)
		var inst: Node3D = _room(room_type, Vector2i.ONE, [])
		var found: bool = false
		for child in inst.get_children():
			if child is MeshInstance3D:
				var mesh: Mesh = (child as MeshInstance3D).mesh
				assert_false(mesh is PrimitiveMesh, "%s room still has a code-built mesh" % piece)
			if child.scene_file_path.ends_with("/%s.glb" % piece):
				found = true
		assert_true(found, "%s room should hold the VoxelGen %s" % [Enums.RoomType.keys()[room_type], piece])
		assert_eq(inst.has_interactable(), room_type != Enums.RoomType.EVENT)


func _kit_path(piece: String) -> String:
	return "res://assets/voxelgen/kit/%s.glb" % piece


func test_a_camera_past_a_wall_hides_it_with_its_corners() -> void:
	var inst: Node3D = _room(Enums.RoomType.COMBAT, Vector2i.ONE, [{"side": "W", "offset": 0}])
	inst.update_cutaway(Vector3(-10.0, 4.0, 0.0))
	for group in inst._kit_groups:
		assert_eq((inst._kit_groups[group] as Node3D).visible, not str(group).contains("W"),
			"group '%s'" % group)
	assert_false(inst.is_side_shown("W"))
	assert_true(inst.is_side_shown("E"))
	inst.end_cutaway()
	assert_true(inst.is_side_shown("W"))


func test_hidden_sides_follow_the_camera_and_the_footprint() -> void:
	var one := Vector2i.ONE
	assert_eq(RoomInstance.hidden_sides(Vector3(0.0, 3.0, 0.0), one), "", "a camera inside hides nothing")
	assert_eq(RoomInstance.hidden_sides(Vector3(0.0, 8.0, 0.0), one), "C", "above: the ceiling")
	assert_eq(RoomInstance.hidden_sides(Vector3(10.0, 8.0, 10.0), one), "SEC")
	assert_eq(RoomInstance.hidden_sides(Vector3(0.0, 3.0, -10.0), one), "N")
	assert_eq(RoomInstance.hidden_sides(Vector3(10.0, 3.0, 0.0), Vector2i(2, 1)), "",
		"still inside a room two cells wide")


func test_a_door_leaf_fills_half_the_doorway() -> void:
	var leaf: Mesh = RoomInstance.kit_mesh("door_leaf")
	assert_not_null(leaf)
	assert_almost_eq(leaf.get_aabb().size.x, RoomInstance.DOOR_WIDTH / 2.0, 0.05)
