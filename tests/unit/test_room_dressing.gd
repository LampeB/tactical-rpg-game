extends GutTest
## What stands along the walls of a dungeon room (docs/dungeon-world-system.md, "Dressing").

const _Bridge = preload("res://scenes/dungeon_world/dungeon_combat_bridge.gd")
const _Room = preload("res://scenes/dungeon_world/room_instance.gd")
const ALL_DOORS: Array = [{"side": "N", "offset": 0}, {"side": "S", "offset": 0},
	{"side": "W", "offset": 0}, {"side": "E", "offset": 0}]
const TYPES: Array = [Enums.RoomType.JUNCTION, Enums.RoomType.EVENT, Enums.RoomType.BOSS, Enums.RoomType.VAULT]


func _layouts(doors: Array) -> Array:
	var out: Array = []
	for n in range(24):
		var data := RoomData.new()
		data.id = "room_%d" % n
		data.room_type = TYPES[n % TYPES.size()]
		out.append(RoomDressing.layout(data, Vector2i.ONE, doors))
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


func test_pieces_do_not_overlap() -> void:
	for layout in _layouts([]):
		var solid: Array = layout.filter(func(it: Dictionary) -> bool: return it["box"] != Vector3.ZERO)
		for i in range(solid.size()):
			for j in range(solid.size()):
				if i != j:
					assert_gt(_gap(solid[i], (solid[j]["at"] as Transform3D).origin), 0.0,
						"%s in %s" % [solid[j]["piece"], solid[i]["piece"]])
