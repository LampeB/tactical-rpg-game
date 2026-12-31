extends GutTest
## Pieces of the stone pattern are chosen by their place, so stones run on from one to the next.


func _at(pos: Vector3, yaw: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), pos)


func test_ground_follows_its_place_and_loops() -> void:
	assert_eq(StonePattern.piece_at("floor_tile", _at(Vector3(1, 0, 3))), "floor_tile_0_1")
	assert_eq(StonePattern.piece_at("floor_tile", _at(Vector3(7, 0, 9))), "floor_tile_0_1", "6 m further")
	assert_eq(StonePattern.piece_at("cobble_tile", _at(Vector3(-1, 0, -3))), "cobble_tile_2_1")


func test_wall_pieces_follow_each_other_along_the_wall() -> void:
	# four walls of a room: along its own +X, each piece is followed by the next one
	for yaw in [0.0, PI, PI / 2.0, -PI / 2.0]:
		var along: Vector3 = Basis(Vector3.UP, yaw).x
		var before: int = -1
		for step in range(8):
			var at: Transform3D = _at(along * (step * 2.0 - 7.0) + Basis(Vector3.UP, yaw).z * -7.75, yaw)
			var file: String = StonePattern.piece_at("wall_segment", at)
			var slot: int = int(file.trim_prefix("wall_segment_"))
			if before >= 0:
				assert_eq(slot, (before + 1) % StonePattern.WALL_LOOP, "yaw %.2f, step %d" % [yaw, step])
			assert_eq(StonePattern.piece_at("wall_upper", at), "wall_upper_%d" % slot, "same stones above")
			before = slot


func test_other_pieces_keep_their_name() -> void:
	assert_eq(StonePattern.piece_at("torch", _at(Vector3(5, 0, 5))), "torch")
	assert_eq(StonePattern.files("torch"), ["torch"] as Array[String])


func test_split_keeps_every_place_and_counts_the_offset() -> void:
	var places: Array = [_at(Vector3(1, 0, 1)), _at(Vector3(3, 0, 1)), _at(Vector3(7, 0, 1))]
	var here: Dictionary = StonePattern.split("floor_tile", places)
	assert_eq((here["floor_tile_0_0"] as Array).size(), 2)
	assert_eq((here["floor_tile_1_0"] as Array).size(), 1)
	# the next room, 16 m east, carries on instead of starting again
	var next: Dictionary = StonePattern.split("floor_tile", places, Vector3(16, 0, 0))
	assert_eq((next["floor_tile_2_0"] as Array).size(), 2)
	assert_eq((next["floor_tile_2_0"] as Array)[0], places[0], "places stay relative to the room")
