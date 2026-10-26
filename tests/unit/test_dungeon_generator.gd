extends GutTest
## Structural fuzz-validation for the procedural dungeon generator.
## Runs every template across many fixed seeds and asserts the invariants the
## dungeon world relies on: connectivity, reciprocal connections, no footprint
## overlap, quest content present, vault↔key pairing.

const DungeonGenerator = preload("res://scripts/systems/dungeon/dungeon_generator.gd")

const SEEDS := [0, 1, 2, 7, 42, 1337, 99999, 123456]
const TEMPLATE_NAMES := ["basement", "forest", "garden", "bandit_toll", "hermit_warning", "salvage_run"]


func _all_generated() -> Array:
	var result: Array = []
	for t in range(TEMPLATE_NAMES.size()):
		for s in range(SEEDS.size()):
			var dd: DungeonData = DungeonGenerator.generate(
				str(TEMPLATE_NAMES[t]), "test_gen_%s_%d" % [TEMPLATE_NAMES[t], SEEDS[s]], SEEDS[s])
			result.append(dd)
	return result


func test_unknown_template_returns_null() -> void:
	assert_null(DungeonGenerator.generate("nonsense", "x", 0))


func test_same_seed_is_deterministic() -> void:
	var a: DungeonData = DungeonGenerator.generate("basement", "d1", 42)
	var b: DungeonData = DungeonGenerator.generate("basement", "d2", 42)
	assert_eq(a.rooms.size(), b.rooms.size())
	for i in range(a.rooms.size()):
		var ra: RoomData = a.rooms[i]
		var rb: RoomData = b.rooms[i]
		assert_eq(ra.grid_position, rb.grid_position)
		assert_eq(ra.room_type, rb.room_type)


func test_generated_dungeons_have_entry_and_rooms() -> void:
	for dd in _all_generated():
		assert_not_null(dd)
		assert_gt(dd.rooms.size(), 3)
		var entry_found: bool = false
		for i in range(dd.rooms.size()):
			if (dd.rooms[i] as RoomData).id == dd.entry_room_id:
				entry_found = true
		assert_true(entry_found, "%s: entry_room_id must exist" % dd.id)


func test_no_footprint_overlaps() -> void:
	for dd in _all_generated():
		var occupied: Dictionary = {}
		for i in range(dd.rooms.size()):
			var room: RoomData = dd.rooms[i]
			for dx in range(maxi(1, room.footprint.x)):
				for dy in range(maxi(1, room.footprint.y)):
					var cell: Vector2i = room.grid_position + Vector2i(dx, dy)
					assert_false(occupied.has(cell),
						"%s: cell %s double-claimed" % [dd.id, str(cell)])
					occupied[cell] = room.id
					assert_true(cell.x >= 0 and cell.y >= 0,
						"%s: negative cell after normalize" % dd.id)


func test_connections_are_reciprocal_and_reachable() -> void:
	for dd in _all_generated():
		var by_id: Dictionary = {}
		for i in range(dd.rooms.size()):
			by_id[(dd.rooms[i] as RoomData).id] = dd.rooms[i]
		var opposite: Dictionary = {"N": "S", "S": "N", "E": "W", "W": "E"}
		for i in range(dd.rooms.size()):
			var room: RoomData = dd.rooms[i]
			var sides: Array = room.connections.keys()
			for s in range(sides.size()):
				var side: String = str(sides[s])
				var nbr_id: String = str(room.connections[side])
				assert_true(by_id.has(nbr_id), "%s: dangling connection %s" % [dd.id, nbr_id])
				var nbr: RoomData = by_id[nbr_id]
				assert_eq(str(nbr.connections.get(str(opposite[side]), "")), room.id,
					"%s: connection %s->%s not reciprocal" % [dd.id, room.id, nbr_id])
		# Flood fill from entry — every room must be reachable.
		var visited: Dictionary = {}
		var queue: Array = [dd.entry_room_id]
		while not queue.is_empty():
			var rid: String = queue.pop_back()
			if visited.has(rid):
				continue
			visited[rid] = true
			var room: RoomData = by_id[rid]
			var sides: Array = room.connections.keys()
			for s in range(sides.size()):
				queue.append(str(room.connections[sides[s]]))
		assert_eq(visited.size(), dd.rooms.size(),
			"%s: %d of %d rooms reachable" % [dd.id, visited.size(), dd.rooms.size()])


func test_quest_content_is_guaranteed() -> void:
	for t in range(TEMPLATE_NAMES.size()):
		var template: String = str(TEMPLATE_NAMES[t])
		var cfg: DungeonGenTemplate = DungeonGenerator.load_template(template)
		assert_not_null(cfg, "template '%s' must load" % template)
		for s in range(SEEDS.size()):
			var dd: DungeonData = DungeonGenerator.generate(template, "qc_%d" % SEEDS[s], SEEDS[s])
			var combats: int = 0
			var collect_total: int = 0
			var has_boss: bool = false
			for i in range(dd.rooms.size()):
				var room: RoomData = dd.rooms[i]
				if room.room_type == Enums.RoomType.COMBAT and not room.encounter_id.is_empty():
					combats += 1
				if room.room_type == Enums.RoomType.BOSS and not room.encounter_id.is_empty():
					has_boss = true
				for e in range(room.events.size()):
					var ev: DungeonEventData = room.events[e]
					if ev.event_type == Enums.DungeonEventType.ADD_ITEM \
							and ev.add_item_id == cfg.collect_item:
						collect_total += ev.add_item_quantity
			assert_eq(combats, cfg.quest_combats,
				"%s seed %d: quest combat count" % [template, SEEDS[s]])
			if not cfg.boss_encounter.is_empty():
				assert_true(has_boss, "%s seed %d: boss required" % [template, SEEDS[s]])
			assert_eq(collect_total, cfg.collect_total,
				"%s seed %d: collect total" % [template, SEEDS[s]])


# =============================================================
# Room manifest (ALWAYS / NEVER / RANDOM)
# =============================================================

func test_should_place_entry_always_ignores_roll() -> void:
	assert_true(DungeonGenerator.should_place_entry(Enums.GenerationMode.ALWAYS, 0.0, 0.99))
	assert_true(DungeonGenerator.should_place_entry(Enums.GenerationMode.ALWAYS, 1.0, 0.0))


func test_should_place_entry_never_ignores_roll() -> void:
	assert_false(DungeonGenerator.should_place_entry(Enums.GenerationMode.NEVER, 1.0, 0.0))
	assert_false(DungeonGenerator.should_place_entry(Enums.GenerationMode.NEVER, 1.0, 0.99))


func test_should_place_entry_random_compares_roll_to_chance() -> void:
	assert_true(DungeonGenerator.should_place_entry(Enums.GenerationMode.RANDOM, 0.5, 0.3))
	assert_false(DungeonGenerator.should_place_entry(Enums.GenerationMode.RANDOM, 0.5, 0.7))


## The hermit is the ONLY way to complete "The Hermit's Warning" (TALK_TO) —
## its manifest entry is ALWAYS, so it must appear in every generated run.
func test_hermit_warning_always_places_the_hermit_npc() -> void:
	for s in range(SEEDS.size()):
		var dd: DungeonData = DungeonGenerator.generate(
			"hermit_warning", "hermit_test_%d" % SEEDS[s], SEEDS[s])
		var found: bool = false
		for i in range(dd.rooms.size()):
			var room: RoomData = dd.rooms[i]
			if room.room_type == Enums.RoomType.NPC and room.npc_ids.has("hermit"):
				found = true
		assert_true(found, "seed %d: hermit must always be placed" % SEEDS[s])


## bandit_toll and hermit_warning explicitly set ITEM_DEAL/SHOP to NEVER —
## they must not appear regardless of seed.
func test_never_mode_entries_are_never_placed() -> void:
	for template in ["bandit_toll", "hermit_warning"]:
		for s in range(SEEDS.size()):
			var dd: DungeonData = DungeonGenerator.generate(
				str(template), "never_test_%s_%d" % [template, SEEDS[s]], SEEDS[s])
			for i in range(dd.rooms.size()):
				var room: RoomData = dd.rooms[i]
				assert_ne(room.room_type, Enums.RoomType.ITEM_DEAL,
					"%s seed %d: ITEM_DEAL must never be placed" % [template, SEEDS[s]])
				assert_ne(room.room_type, Enums.RoomType.SHOP,
					"%s seed %d: SHOP must never be placed" % [template, SEEDS[s]])


func test_locked_vaults_always_have_a_key_event() -> void:
	for dd in _all_generated():
		for i in range(dd.rooms.size()):
			var room: RoomData = dd.rooms[i]
			if room.room_type != Enums.RoomType.VAULT or room.vault_key_flag.is_empty():
				continue
			var key_found: bool = false
			for j in range(dd.rooms.size()):
				var other: RoomData = dd.rooms[j]
				for e in range(other.events.size()):
					var ev: DungeonEventData = other.events[e]
					if ev.event_type == Enums.DungeonEventType.BLESSING \
							and ev.blessing_flag == room.vault_key_flag:
						key_found = true
			assert_true(key_found,
				"%s: locked vault '%s' has no key event" % [dd.id, room.id])


func test_combat_cells_valid_in_large_rooms() -> void:
	for dd in _all_generated():
		for i in range(dd.rooms.size()):
			var room: RoomData = dd.rooms[i]
			for c in range(room.combat_cells.size()):
				var cc: DungeonCombatCellData = room.combat_cells[c]
				assert_true(cc.cell.x >= 0 and cc.cell.x < room.footprint.x \
					and cc.cell.y >= 0 and cc.cell.y < room.footprint.y,
					"%s: combat cell outside footprint in '%s'" % [dd.id, room.id])
				assert_false(cc.encounter_id.is_empty(),
					"%s: combat cell without encounter in '%s'" % [dd.id, room.id])
