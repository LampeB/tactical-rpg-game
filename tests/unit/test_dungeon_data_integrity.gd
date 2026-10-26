extends GutTest
## Data-integrity tests for all DungeonData .tres files in data/dungeons/.
## Mirrors the pattern from test_crafting_recipes.gd — no scene loading,
## no autoload state, pure resource validation.
##
## Catches: typos in room IDs, missing entry rooms, broken connection graphs,
## empty encounter IDs on combat rooms, broken PASSAGE targets.


const DUNGEONS_DIR := "res://data/dungeons/"

## Room types that require a non-empty encounter_id.
const COMBAT_ROOM_TYPES: Array = [
	Enums.RoomType.COMBAT,
	Enums.RoomType.BOSS,
	Enums.RoomType.CHALLENGE,
]


func _load_all_dungeons() -> Array:
	var result: Array = []
	var dir := DirAccess.open(DUNGEONS_DIR)
	if not dir:
		return result
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if not dir.current_is_dir() and entry.ends_with(".tres"):
			var res: Resource = load(DUNGEONS_DIR + entry)
			if res is DungeonData:
				result.append(res)
		entry = dir.get_next()
	dir.list_dir_end()
	return result


func _room_ids_for(dungeon: DungeonData) -> Array:
	var ids: Array = []
	for i in range(dungeon.rooms.size()):
		var room: RoomData = dungeon.rooms[i]
		ids.append(room.id)
	return ids


# === catalog ===

func test_at_least_one_dungeon_exists() -> void:
	assert_gt(_load_all_dungeons().size(), 0,
		"Expected at least one DungeonData .tres in data/dungeons/")


# === identity ===

func test_all_dungeons_have_non_empty_id() -> void:
	for dungeon in _load_all_dungeons():
		assert_ne(dungeon.id, "",
			"DungeonData must have a non-empty id (file in data/dungeons/)")


func test_all_dungeons_have_display_name() -> void:
	for dungeon in _load_all_dungeons():
		assert_ne(dungeon.display_name, "",
			"Dungeon '%s' has no display_name" % dungeon.id)


# === structure ===

func test_all_dungeons_have_at_least_one_room() -> void:
	for dungeon in _load_all_dungeons():
		assert_gt(dungeon.rooms.size(), 0,
			"Dungeon '%s' has no rooms" % dungeon.id)


func test_all_dungeons_have_non_empty_entry_room_id() -> void:
	for dungeon in _load_all_dungeons():
		assert_ne(dungeon.entry_room_id, "",
			"Dungeon '%s' must have a non-empty entry_room_id" % dungeon.id)


func test_entry_room_id_references_existing_room() -> void:
	for dungeon in _load_all_dungeons():
		var ids := _room_ids_for(dungeon)
		assert_true(dungeon.entry_room_id in ids,
			"Dungeon '%s' entry_room_id '%s' does not match any room" % [
				dungeon.id, dungeon.entry_room_id])


func test_all_rooms_have_non_empty_id() -> void:
	for dungeon in _load_all_dungeons():
		for i in range(dungeon.rooms.size()):
			var room: RoomData = dungeon.rooms[i]
			assert_ne(room.id, "",
				"Dungeon '%s' has a room with empty id at index %d" % [dungeon.id, i])


func test_room_ids_unique_within_dungeon() -> void:
	for dungeon in _load_all_dungeons():
		var seen: Dictionary = {}
		for i in range(dungeon.rooms.size()):
			var room: RoomData = dungeon.rooms[i]
			assert_false(seen.has(room.id),
				"Dungeon '%s' has duplicate room id '%s'" % [dungeon.id, room.id])
			seen[room.id] = true


func test_room_connections_reference_existing_rooms() -> void:
	for dungeon in _load_all_dungeons():
		var valid_ids := _room_ids_for(dungeon)
		for i in range(dungeon.rooms.size()):
			var room: RoomData = dungeon.rooms[i]
			var dirs: Array = room.connections.keys()
			for j in range(dirs.size()):
				var dir: String = dirs[j]
				var neighbor_id: String = room.connections[dir]
				assert_true(neighbor_id in valid_ids,
					"Dungeon '%s' room '%s': connection '%s' → '%s' is not a valid room id" % [
						dungeon.id, room.id, dir, neighbor_id])


# === room-type constraints ===

func test_combat_boss_challenge_rooms_have_encounter_id() -> void:
	for dungeon in _load_all_dungeons():
		for i in range(dungeon.rooms.size()):
			var room: RoomData = dungeon.rooms[i]
			if room.room_type in COMBAT_ROOM_TYPES:
				assert_ne(room.encounter_id, "",
					"Dungeon '%s' room '%s' (type %d) must have a non-empty encounter_id" % [
						dungeon.id, room.id, room.room_type])


func test_passage_rooms_have_target_room_id() -> void:
	for dungeon in _load_all_dungeons():
		for i in range(dungeon.rooms.size()):
			var room: RoomData = dungeon.rooms[i]
			if room.room_type == Enums.RoomType.PASSAGE:
				assert_ne(room.passage_target_room_id, "",
					"Dungeon '%s' PASSAGE room '%s' must have passage_target_room_id" % [
						dungeon.id, room.id])


func test_passage_target_references_existing_room() -> void:
	for dungeon in _load_all_dungeons():
		var valid_ids := _room_ids_for(dungeon)
		for i in range(dungeon.rooms.size()):
			var room: RoomData = dungeon.rooms[i]
			if room.room_type == Enums.RoomType.PASSAGE \
					and not room.passage_target_room_id.is_empty():
				assert_true(room.passage_target_room_id in valid_ids,
					"PASSAGE room '%s' target '%s' not found in dungeon '%s'" % [
						room.id, room.passage_target_room_id, dungeon.id])


func test_rest_rooms_have_positive_heal_percent() -> void:
	for dungeon in _load_all_dungeons():
		for i in range(dungeon.rooms.size()):
			var room: RoomData = dungeon.rooms[i]
			if room.room_type == Enums.RoomType.REST:
				assert_gt(room.heal_percent, 0.0,
					"REST room '%s' in dungeon '%s' must have heal_percent > 0" % [
						room.id, dungeon.id])


func test_room_footprints_are_positive() -> void:
	for dungeon in _load_all_dungeons():
		for i in range(dungeon.rooms.size()):
			var room: RoomData = dungeon.rooms[i]
			assert_true(room.footprint.x >= 1 and room.footprint.y >= 1,
				"Room '%s' in dungeon '%s' has non-positive footprint %s" % [
					room.id, dungeon.id, str(room.footprint)])


func test_room_footprints_do_not_overlap() -> void:
	## Every grid cell may belong to at most one room. Guards hand-authored
	## dungeons today and generator output later.
	for dungeon in _load_all_dungeons():
		var occupied: Dictionary = {}
		for i in range(dungeon.rooms.size()):
			var room: RoomData = dungeon.rooms[i]
			for dx in range(maxi(1, room.footprint.x)):
				for dy in range(maxi(1, room.footprint.y)):
					var cell: Vector2i = room.grid_position + Vector2i(dx, dy)
					assert_false(occupied.has(cell),
						"Cell %s claimed by both '%s' and '%s' in dungeon '%s'" % [
							str(cell), str(occupied.get(cell, "")), room.id, dungeon.id])
					occupied[cell] = room.id


func test_combat_cells_lie_within_their_room_footprint() -> void:
	for dungeon in _load_all_dungeons():
		for i in range(dungeon.rooms.size()):
			var room: RoomData = dungeon.rooms[i]
			for c in range(room.combat_cells.size()):
				var cc: DungeonCombatCellData = room.combat_cells[c]
				assert_true(
					cc.cell.x >= 0 and cc.cell.x < maxi(1, room.footprint.x) \
					and cc.cell.y >= 0 and cc.cell.y < maxi(1, room.footprint.y),
					"Combat cell %s outside footprint of room '%s' in dungeon '%s'" % [
						str(cc.cell), room.id, dungeon.id])
