extends RefCounted
## Creates DungeonData in memory for the three procedural task dungeons.
## Call DungeonManager.register_generated_dungeon() before pushing the dungeon scene.

static func generate(template: String, dungeon_id: String) -> DungeonData:
	match template:
		"basement": return _basement(dungeon_id)
		"forest": return _forest(dungeon_id)
		"garden": return _garden(dungeon_id)
	push_error("DungeonGenerator: unknown template '%s'" % template)
	return null


# ── Basement ──────────────────────────────────────────────────────────────────
# [EXIT] → [COMBAT slimes] → [COMBAT wolves] → [JUNCTION]
# (0,0)        (1,0)              (2,0)            (3,0)
# KILL_ALL: both combat rooms must be cleared.

static func _basement(dungeon_id: String) -> DungeonData:
	var entrance := _room("room_entrance", "Basement Stairs", Enums.RoomType.EXIT,
		"A narrow staircase leads back up to the surface.", Vector2i(0, 0))
	entrance.connections = {"E": "room_slime_chamber"}

	var slimes := _room("room_slime_chamber", "Slime Chamber", Enums.RoomType.COMBAT,
		"The floor is slick with a foul residue. Fat, gelatinous shapes pulse in the gloom.",
		Vector2i(1, 0))
	slimes.connections = {"W": "room_entrance", "E": "room_storage_den"}
	slimes.encounter_id = "encounter_slimes"

	var wolves := _room("room_storage_den", "Storage Den", Enums.RoomType.COMBAT,
		"Gnawed bones and shredded sacking. Something large has been nesting here.",
		Vector2i(2, 0))
	wolves.connections = {"W": "room_slime_chamber", "E": "room_back_corner"}
	wolves.encounter_id = "encounter_wolves"

	var back := _room("room_back_corner", "Back Corner", Enums.RoomType.JUNCTION,
		"A dead end. A rusted grate in the floor covers a drain clogged with old refuse.",
		Vector2i(3, 0))
	back.connections = {"W": "room_storage_den"}

	return _dungeon(dungeon_id, "The Basement", Enums.DungeonType.CAVE,
		"A damp, vermin-infested basement. Nothing gets out.",
		"room_entrance", 4, 1, [entrance, slimes, wolves, back])


# ── Forest ────────────────────────────────────────────────────────────────────
#          [EVENT berry ×2]
#               (1,0)
#                |N
# [EXIT] → [JUNC] → [COMBAT] → [EVENT berry ×2] → [COMBAT] → [EVENT berry ×1]
# (0,1)     (1,1)    (2,1)          (3,1)           (4,1)          (5,1)
# COLLECT 5 moonberries total across the three EVENT rooms.

static func _forest(dungeon_id: String) -> DungeonData:
	var edge := _room("room_forest_edge", "Forest Edge", Enums.RoomType.EXIT,
		"The forest thins here. You can find your way back from this point.", Vector2i(0, 1))
	edge.connections = {"E": "room_forest_path"}

	var path := _room("room_forest_path", "Forest Path", Enums.RoomType.JUNCTION,
		"A fork in the trail. The undergrowth is thick in every direction.", Vector2i(1, 1))
	path.connections = {"W": "room_forest_edge", "E": "room_overgrown_clearing", "N": "room_mossy_hollow"}

	var hollow := _room("room_mossy_hollow", "Mossy Hollow", Enums.RoomType.EVENT,
		"A quiet, shaded dip in the ground. Pale berries cluster along the roots.", Vector2i(1, 0))
	hollow.connections = {"S": "room_forest_path"}
	hollow.events.assign([_moonberry_event("event_hollow_berries", 2)])

	var clearing := _room("room_overgrown_clearing", "Overgrown Clearing", Enums.RoomType.COMBAT,
		"The trees give way to a wide clearing — but something restless stirs here.",
		Vector2i(2, 1))
	clearing.connections = {"W": "room_forest_path", "E": "room_berry_thicket"}
	clearing.encounter_id = "encounter_forest_elemental"

	var thicket := _room("room_berry_thicket", "Berry Thicket", Enums.RoomType.EVENT,
		"Dense brambles heavy with pale, luminescent fruit.", Vector2i(3, 1))
	thicket.connections = {"W": "room_overgrown_clearing", "E": "room_deep_grove"}
	thicket.events.assign([_moonberry_event("event_thicket_berries", 2)])

	var grove := _room("room_deep_grove", "Deep Grove", Enums.RoomType.COMBAT,
		"Ancient trees press close. Something moves between them with purpose.", Vector2i(4, 1))
	grove.connections = {"W": "room_berry_thicket", "E": "room_sunlit_glade"}
	grove.encounter_id = "encounter_forest_elemental"

	var glade := _room("room_sunlit_glade", "Sunlit Glade", Enums.RoomType.EVENT,
		"A rare gap in the canopy floods this spot with warm light. A single moonberry catches the sun.",
		Vector2i(5, 1))
	glade.connections = {"W": "room_deep_grove"}
	glade.events.assign([_moonberry_event("event_glade_berry", 1)])

	return _dungeon(dungeon_id, "Moonberry Forest", Enums.DungeonType.FOREST,
		"A dense forest where moonberries grow deep in the undergrowth.",
		"room_forest_edge", 6, 2, [edge, path, hollow, clearing, thicket, grove, glade])


# ── Garden ────────────────────────────────────────────────────────────────────
#                     [COMBAT wolves]
#                          (1,0)
#                            |N
# [EXIT] → [EVENT fountain] → [JUNC] → [JUNC] → [BOSS minotaur]
# (0,1)          (1,1)         (2,1)    (3,1)        (4,1)
# Wait — fountain is at (1,1) and garden_beds (combat) is at (1,0) N of fountain.

static func _garden(dungeon_id: String) -> DungeonData:
	var gate := _room("room_garden_gate", "Garden Gate", Enums.RoomType.EXIT,
		"Ornate wrought-iron gates, left ajar. The path back out.", Vector2i(0, 1))
	gate.connections = {"E": "room_garden_fountain"}

	var fountain_ev := DungeonEventData.new()
	fountain_ev.id = "event_fountain"
	fountain_ev.event_type = Enums.DungeonEventType.INSPECTION
	fountain_ev.weight = 1.0
	fountain_ev.one_shot = true
	fountain_ev.inspection_text = "A stone fountain, long dry. The carved figures around the basin have been worn smooth by decades of rain. Something large has been through here recently — the flagstones are cracked and upturned."

	var fountain := _room("room_garden_fountain", "Ornamental Fountain", Enums.RoomType.EVENT,
		"A formal garden around a dry stone fountain. The flower beds have been trampled.", Vector2i(1, 1))
	fountain.connections = {"W": "room_garden_gate", "E": "room_hedge_row", "N": "room_garden_beds"}
	fountain.events.assign([fountain_ev])

	var beds := _room("room_garden_beds", "Garden Beds", Enums.RoomType.COMBAT,
		"Raised planting beds, all overturned. A pair of wolves prowl the rows.", Vector2i(1, 0))
	beds.connections = {"S": "room_garden_fountain"}
	beds.encounter_id = "encounter_wolves"

	var hedge := _room("room_hedge_row", "Hedge Row", Enums.RoomType.JUNCTION,
		"A long corridor of clipped hedges. Topiary animals line the path — a lion, a horse, a bull.",
		Vector2i(2, 1))
	hedge.connections = {"W": "room_garden_fountain", "E": "room_rose_garden"}

	var rose := _room("room_rose_garden", "Rose Garden", Enums.RoomType.JUNCTION,
		"Dead rose canes tangle the arbour frames. The smell of crushed petals is overwhelming.",
		Vector2i(3, 1))
	rose.connections = {"W": "room_hedge_row", "E": "room_topiary_den"}

	var boss := _room("room_topiary_den", "Topiary Den", Enums.RoomType.BOSS,
		"A wide circular clearing at the garden's heart. A massive topiary bull stands at the centre — then moves.",
		Vector2i(4, 1))
	boss.connections = {"W": "room_rose_garden"}
	boss.encounter_id = "encounter_minotaur"

	return _dungeon(dungeon_id, "The Manor Garden", Enums.DungeonType.RUINS,
		"The overgrown grounds of a manor house. Something dangerous has taken up residence.",
		"room_garden_gate", 5, 2, [gate, fountain, beds, hedge, rose, boss])


# ── Helpers ───────────────────────────────────────────────────────────────────

static func _room(id: String, name: String, type: Enums.RoomType, desc: String, pos: Vector2i) -> RoomData:
	var r := RoomData.new()
	r.id = id
	r.display_name = name
	r.room_type = type
	r.first_visit_description = desc
	r.grid_position = pos
	return r


static func _moonberry_event(id: String, qty: int) -> DungeonEventData:
	var ev := DungeonEventData.new()
	ev.id = id
	ev.event_type = Enums.DungeonEventType.ADD_ITEM
	ev.weight = 1.0
	ev.one_shot = true
	ev.add_item_id = "moonberry"
	ev.add_item_quantity = qty
	return ev


static func _dungeon(id: String, name: String, dtype: Enums.DungeonType, desc: String,
		entry: String, w: int, h: int, rooms: Array) -> DungeonData:
	var dd := DungeonData.new()
	dd.id = id
	dd.display_name = name
	dd.dungeon_type = dtype
	dd.description = desc
	dd.entry_room_id = entry
	dd.grid_width = w
	dd.grid_height = h
	dd.rooms.assign(rooms)
	return dd
