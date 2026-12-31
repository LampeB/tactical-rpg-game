extends GutTest
## What stands along the walls of a dungeon room (docs/dungeon-world-system.md, "Dressing").

const _Bridge = preload("res://scenes/dungeon_world/dungeon_combat_bridge.gd")
const _Room = preload("res://scenes/dungeon_world/room_instance.gd")
const ALL_DOORS: Array = [{"side": "N", "offset": 0}, {"side": "S", "offset": 0},
	{"side": "W", "offset": 0}, {"side": "E", "offset": 0}]
const TYPES: Array = [Enums.RoomType.JUNCTION, Enums.RoomType.EVENT, Enums.RoomType.BOSS, Enums.RoomType.VAULT]


func _layouts(doors: Array, footprint := Vector2i.ONE) -> Array:
	var out: Array = []
	for n in range(24):
		var data := RoomData.new()
		data.id = "room_%d" % n
		data.room_type = TYPES[n % TYPES.size()]
		out.append(RoomDressing.layout(data, footprint, doors))
	return out


## Distance on the ground from a point to a solid piece.
func _gap(it: Dictionary, at: Vector3) -> float:
	var local: Vector3 = (it["at"] as Transform3D).affine_inverse() * at
	var box: Vector3 = it["box"]
	return Vector2(maxf(absf(local.x) - box.x / 2.0, 0.0), maxf(absf(local.z) - box.z / 2.0, 0.0)).length()


func test_a_room_is_the_same_each_time() -> void:
	assert_eq(_layouts([]), _layouts([]))


func test_every_piece_has_a_model() -> void:
	for piece: String in RoomDressing.SIZES:
		assert_not_null(_Room._kit_scene(piece), piece)


func test_no_piece_stands_where_a_fighter_does() -> void:
	var slots: Array = _Bridge._PLAYER_POSITIONS + _Bridge._ENEMY_POSITIONS
	var closest: float = 99.0
	for layout in _layouts([]):
		for it in layout:
			if it["box"] == Vector3.ZERO:
				continue
			for slot: Vector3 in slots:
				for k in range(4):  # the arena is turned to the door the party came by
					closest = minf(closest, _gap(it, slot.rotated(Vector3.UP, k * PI / 2.0)))
	assert_gt(closest, 0.3, "the closest piece is %.2f m from a slot" % closest)


func test_doors_stay_clear() -> void:
	for layout in _layouts(ALL_DOORS):
		for it in layout:
			if it["box"] == Vector3.ZERO:
				continue
			for k in range(4):
				for step in [5.5, 6.5, 7.5]:
					var at: Vector3 = Vector3(0.0, 0.0, step).rotated(Vector3.UP, k * PI / 2.0)
					assert_gt(_gap(it, at), _Room.DOOR_WIDTH / 2.0, "%s in front of a door" % it["piece"])


## How deep two solid pieces run into each other on the ground, 0 or less when apart
## (the smallest overlap of the two boxes along their own axes).
func _overlap(a: Dictionary, b: Dictionary) -> float:
	var least: float = INF
	var apart: Vector3 = (b["at"] as Transform3D).origin - (a["at"] as Transform3D).origin
	for it in [a, b]:
		for axis: Vector3 in [(it["at"] as Transform3D).basis.x, (it["at"] as Transform3D).basis.z]:
			var reach: float = 0.0
			for piece in [a, b]:
				var turned: Basis = (piece["at"] as Transform3D).basis
				var box: Vector3 = piece["box"]
				reach += absf(turned.x.dot(axis)) * box.x / 2.0 + absf(turned.z.dot(axis)) * box.z / 2.0
			least = minf(least, reach - absf(apart.dot(axis)))
	return least


func test_pieces_do_not_overlap_in_rooms_of_any_size() -> void:
	for footprint: Vector2i in [Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2)]:
		var worst: float = -INF
		var where: String = ""
		for layout in _layouts([], footprint):
			var solid: Array = layout.filter(func(it: Dictionary) -> bool: return it["box"] != Vector3.ZERO)
			for i in range(solid.size()):
				for j in range(i):
					var deep: float = _overlap(solid[i], solid[j])
					if deep > worst:
						worst = deep
						where = "%s and %s" % [solid[i]["piece"], solid[j]["piece"]]
		assert_lt(worst, 0.05, "%s in a room of %s cells" % [where, footprint])


func test_pieces_stay_along_the_walls() -> void:
	for layout in _layouts([]):
		for it in layout:
			if it["side"] == "":
				continue
			var at: Vector3 = (it["at"] as Transform3D).origin
			var to_edge: float = RoomDressing.ROOM / 2.0 - maxf(absf(at.x), absf(at.z))
			assert_lt(to_edge + (RoomDressing.SIZES[it["piece"]] as Vector3).z / 2.0, RoomDressing.DEPTH, it["piece"])
