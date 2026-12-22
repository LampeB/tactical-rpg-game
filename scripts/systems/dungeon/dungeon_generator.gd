extends RefCounted
## Procedural task-dungeon generator. Composes DungeonData from the room
## vocabulary (footprints, special rooms, embedded combat cells, events).
## Call DungeonManager.register_generated_dungeon() before pushing the scene.
##
## Layout: a west→east corridor spine (entrance is an EXIT-typed room — task
## dungeons are entered and left through the same door), quest content
## distributed along the spine, then branch rooms attached north/south:
## large multi-cell rooms first (two-pass placement), then room_manifest
## entries (ALWAYS/NEVER/RANDOM — see DungeonGenRoomEntry).
##
## Templates are DungeonGenTemplate resources under data/dungeon_templates/,
## looked up by filename (the "basement"/"forest"/"garden"/... id used by
## QuestData.dungeon_template and MapLocationData.dungeon_id).
##
## Pass rng_seed >= 0 for deterministic output (tests, save resume); -1 draws
## a random seed. The seed used is stored on the DungeonData (generator_seed),
## so generate(template, id, seed, boss) rebuilds the same layout.
## A non-empty boss_encounter replaces the template's boss_encounter (mission
## dungeons: the mission picks the boss, the template the rooms).

const TEMPLATE_DIR := "res://data/dungeon_templates/"

const SPINE_Y := 2  # leaves two rows above for north branches (incl. 2x2 rooms)


static func _template_path(template_id: String) -> String:
	return TEMPLATE_DIR + template_id + ".tres"


static func has_template(template_id: String) -> bool:
	return ResourceLoader.exists(_template_path(template_id))


static func load_template(template_id: String) -> DungeonGenTemplate:
	var path: String = _template_path(template_id)
	if not ResourceLoader.exists(path):
		return null
	return load(path) as DungeonGenTemplate


static func generate(template_id: String, dungeon_id: String, rng_seed: int = -1,
		boss_encounter: String = "") -> DungeonData:
	var cfg: DungeonGenTemplate = load_template(template_id)
	if not cfg:
		push_error("DungeonGenerator: unknown template '%s'" % template_id)
		return null
	var used_seed: int = rng_seed if rng_seed >= 0 else randi()
	var rng := RandomNumberGenerator.new()
	rng.seed = used_seed

	var ctx: Dictionary = {
		"rng": rng,
		"cfg": cfg,
		"dungeon_id": dungeon_id,
		"occupied": {},          # Vector2i -> room id
		"rooms": [],             # Array of RoomData
		"names": cfg.room_names.duplicate(),
		"next_id": 0,
	}

	# --- 1. Spine: entrance + corridor of junctions west→east -----------------
	var entrance: RoomData = _place(ctx, "Way Out", Enums.RoomType.EXIT,
		"The way back out. The task is not done yet.", Vector2i(0, SPINE_Y), Vector2i.ONE)
	var spine: Array = [entrance]
	var spine_len: int = rng.randi_range(cfg.spine_min, cfg.spine_max)
	for i in range(spine_len):
		var prev: RoomData = spine[spine.size() - 1]
		var pos: Vector2i = prev.grid_position + Vector2i(1, 0)
		var room: RoomData = _place(ctx, _pick_name(ctx), Enums.RoomType.JUNCTION,
			"", pos, Vector2i.ONE)
		_connect(prev, room, "E")
		spine.append(room)

	# --- 2. Quest content on the spine ----------------------------------------
	# Combat rooms (never the entrance) — encounters cycle the template list.
	var combat_slots: Array = _pick_spine_slots(ctx, spine, cfg.quest_combats)
	for i in range(combat_slots.size()):
		var room: RoomData = combat_slots[i]
		room.room_type = Enums.RoomType.COMBAT
		room.encounter_id = _encounter_for(ctx, i)
		room.first_visit_description = "Something hostile stirs here."

	# Boss at the far east end (gates the exit until defeated).
	var boss_id: String = boss_encounter if not boss_encounter.is_empty() else cfg.boss_encounter
	if not boss_id.is_empty():
		var last: RoomData = spine[spine.size() - 1]
		var boss: RoomData = _place(ctx, "The Lair", Enums.RoomType.BOSS,
			"Something enormous has made its home here.",
			last.grid_position + Vector2i(1, 0), Vector2i.ONE)
		boss.encounter_id = boss_id
		_connect(last, boss, "E")

	# Collect quest: ADD_ITEM events spread across EVENT rooms on the spine.
	if cfg.collect_total > 0:
		var event_slots: Array = _pick_spine_slots(ctx, spine, cfg.collect_rooms)
		var remaining: int = cfg.collect_total
		for i in range(event_slots.size()):
			var room: RoomData = event_slots[i]
			room.room_type = Enums.RoomType.EVENT
			room.first_visit_description = "Something worth collecting catches your eye."
			var slots_after: int = event_slots.size() - 1 - i
			var qty: int
			if slots_after == 0:
				qty = remaining  # last room takes the rest
			else:
				qty = rng.randi_range(1, maxi(1, remaining - slots_after))
			qty = clampi(qty, 1, remaining)
			remaining -= qty
			var ev := DungeonEventData.new()
			ev.id = "%s_collect_%d" % [str(ctx["dungeon_id"]), i]
			ev.event_type = Enums.DungeonEventType.ADD_ITEM
			ev.one_shot = true
			ev.add_item_id = cfg.collect_item
			ev.add_item_quantity = qty
			room.events.append(ev)

	# --- 3. Branches: two-pass — large rooms first, then manifest entries -----
	if rng.randf() < cfg.large_room_chance:
		_attach_large_room(ctx, spine)

	for m in range(cfg.room_manifest.size()):
		var entry: DungeonGenRoomEntry = cfg.room_manifest[m]
		if not entry or entry.generation_mode == Enums.GenerationMode.NEVER:
			continue
		for c in range(maxi(1, entry.count)):
			if should_place_entry(entry.generation_mode, entry.chance, rng.randf()):
				var placed: RoomData = _attach_branch(ctx, spine, entry.room_type, Vector2i.ONE)
				if placed and entry.room_type == Enums.RoomType.NPC and not entry.npc_id.is_empty():
					placed.npc_ids = [entry.npc_id]

	# Vault + key pair: the vault is worthless without its key event room.
	if rng.randf() < cfg.vault_chance:
		var key_flag: String = "%s_vault_key" % dungeon_id
		var vault: RoomData = _attach_branch(ctx, spine, Enums.RoomType.VAULT, Vector2i.ONE)
		var key_room: RoomData = _attach_branch(ctx, spine, Enums.RoomType.EVENT, Vector2i.ONE)
		if vault and key_room:
			vault.vault_key_flag = key_flag
			vault.first_visit_description = "A reinforced door with a keyhole sigil."
			key_room.first_visit_description = "Something glints in the debris."
			var key_ev := DungeonEventData.new()
			key_ev.id = "%s_vault_key_ev" % dungeon_id
			key_ev.event_type = Enums.DungeonEventType.BLESSING
			key_ev.one_shot = true
			key_ev.blessing_text = "Beneath the debris you find a small iron key stamped with a keyhole sigil."
			key_ev.blessing_flag = key_flag
			key_room.events.append(key_ev)
		elif vault:
			# No space for the key room — an unlocked vault beats a dead one.
			vault.vault_key_flag = ""

	# --- 4. Normalize grid + build DungeonData --------------------------------
	_normalize_positions(ctx)
	var dd := DungeonData.new()
	dd.id = dungeon_id
	dd.display_name = cfg.display_name
	dd.dungeon_type = cfg.dungeon_type
	dd.description = cfg.description
	dd.entry_room_id = entrance.id
	var extent: Vector2i = _grid_extent(ctx)
	dd.grid_width = extent.x
	dd.grid_height = extent.y
	dd.rooms.assign(ctx["rooms"])
	dd.generator_template = template_id
	dd.generator_seed = used_seed
	dd.generator_boss = boss_encounter
	return dd


## Pure decision for one manifest-entry copy — unit-testable without RNG.
## `roll` is a [0,1) sample the caller already drew (used only for RANDOM).
static func should_place_entry(mode: Enums.GenerationMode, chance: float, roll: float) -> bool:
	match mode:
		Enums.GenerationMode.ALWAYS:
			return true
		Enums.GenerationMode.NEVER:
			return false
		Enums.GenerationMode.RANDOM:
			return roll < chance
	return false


# =============================================================
# Placement helpers
# =============================================================

static func _place(ctx: Dictionary, display_name: String, room_type: Enums.RoomType,
		desc: String, pos: Vector2i, footprint: Vector2i) -> RoomData:
	var room := RoomData.new()
	room.id = "gen_r%d" % int(ctx["next_id"])
	ctx["next_id"] = int(ctx["next_id"]) + 1
	room.display_name = display_name
	room.room_type = room_type
	room.first_visit_description = desc
	room.grid_position = pos
	room.footprint = footprint
	for dx in range(footprint.x):
		for dy in range(footprint.y):
			(ctx["occupied"] as Dictionary)[pos + Vector2i(dx, dy)] = room.id
	(ctx["rooms"] as Array).append(room)
	return room


## True when every cell of a footprint at pos is free.
static func _area_free(ctx: Dictionary, pos: Vector2i, footprint: Vector2i) -> bool:
	var occupied: Dictionary = ctx["occupied"]
	for dx in range(footprint.x):
		for dy in range(footprint.y):
			if occupied.has(pos + Vector2i(dx, dy)):
				return false
	return true


const _OPPOSITE := {"N": "S", "S": "N", "E": "W", "W": "E"}

## Links two rooms: side is from `a` toward `b`.
static func _connect(a: RoomData, b: RoomData, side: String) -> void:
	a.connections[side] = b.id
	b.connections[str(_OPPOSITE[side])] = a.id


## Picks n distinct plain-junction spine rooms (never the entrance).
static func _pick_spine_slots(ctx: Dictionary, spine: Array, n: int) -> Array:
	var rng: RandomNumberGenerator = ctx["rng"]
	var candidates: Array = []
	for i in range(1, spine.size()):
		var room: RoomData = spine[i]
		if room.room_type == Enums.RoomType.JUNCTION:
			candidates.append(room)
	var picked: Array = []
	for i in range(mini(n, candidates.size())):
		picked.append(candidates.pop_at(rng.randi_range(0, candidates.size() - 1)))
	return picked


static func _encounter_for(ctx: Dictionary, index: int) -> String:
	var cfg: DungeonGenTemplate = ctx["cfg"]
	if cfg.encounters.is_empty():
		return ""
	return str(cfg.encounters[index % cfg.encounters.size()])


static func _pick_name(ctx: Dictionary) -> String:
	var names: Array = ctx["names"]
	if names.is_empty():
		return "Chamber %d" % int(ctx["next_id"])
	var rng: RandomNumberGenerator = ctx["rng"]
	return str(names.pop_at(rng.randi_range(0, names.size() - 1)))


## Attaches a branch room north or south of a random spine room.
## Returns null when no free adjacent slot exists (dense layouts).
static func _attach_branch(ctx: Dictionary, spine: Array, room_type: Enums.RoomType,
		footprint: Vector2i) -> RoomData:
	var rng: RandomNumberGenerator = ctx["rng"]
	var order: Array = []
	for i in range(1, spine.size()):
		order.append(spine[i])
	while not order.is_empty():
		var parent: RoomData = order.pop_at(rng.randi_range(0, order.size() - 1))
		var sides: Array = ["N", "S"] if rng.randf() < 0.5 else ["S", "N"]
		for s in range(sides.size()):
			var side: String = sides[s]
			# One branch per side per parent — the connections dict is keyed by side.
			if parent.connections.has(side):
				continue
			var pos: Vector2i = parent.grid_position + (Vector2i(0, -footprint.y) \
				if side == "N" else Vector2i(0, 1))
			if not _area_free(ctx, pos, footprint):
				continue
			var room: RoomData = _place(ctx, _pick_name(ctx), room_type, "", pos, footprint)
			_connect(parent, room, side)
			return room
	return null


## Attaches a multi-cell room (2x2 or 2x1) with embedded combat cells.
static func _attach_large_room(ctx: Dictionary, spine: Array) -> RoomData:
	var rng: RandomNumberGenerator = ctx["rng"]
	var footprint: Vector2i = Vector2i(2, 2) if rng.randf() < 0.6 else Vector2i(2, 1)
	var room: RoomData = _attach_branch(ctx, spine, Enums.RoomType.JUNCTION, footprint)
	if not room:
		return null
	room.first_visit_description = "A vast open space. Watch your step."
	# 1-2 embedded combat cells on distinct tiles (never the door-side origin cell).
	var cells: Array = []
	for dx in range(footprint.x):
		for dy in range(footprint.y):
			if dx == 0 and dy == 0:
				continue
			cells.append(Vector2i(dx, dy))
	var count: int = mini(rng.randi_range(1, 2), cells.size())
	for i in range(count):
		var cell: Vector2i = cells.pop_at(rng.randi_range(0, cells.size() - 1))
		var cc := DungeonCombatCellData.new()
		cc.cell = cell
		cc.encounter_id = _encounter_for(ctx, i)
		room.combat_cells.append(cc)
	return room


## Shifts all rooms so the minimum grid coordinate is (0,0).
static func _normalize_positions(ctx: Dictionary) -> void:
	var rooms: Array = ctx["rooms"]
	var min_pos := Vector2i(999999, 999999)
	for i in range(rooms.size()):
		var room: RoomData = rooms[i]
		min_pos.x = mini(min_pos.x, room.grid_position.x)
		min_pos.y = mini(min_pos.y, room.grid_position.y)
	for i in range(rooms.size()):
		var room: RoomData = rooms[i]
		room.grid_position -= min_pos


static func _grid_extent(ctx: Dictionary) -> Vector2i:
	var rooms: Array = ctx["rooms"]
	var max_pos := Vector2i.ZERO
	for i in range(rooms.size()):
		var room: RoomData = rooms[i]
		max_pos.x = maxi(max_pos.x, room.grid_position.x + maxi(1, room.footprint.x))
		max_pos.y = maxi(max_pos.y, room.grid_position.y + maxi(1, room.footprint.y))
	return max_pos
