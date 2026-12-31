extends Node3D
## One room in the 3D dungeon world. Builds the floor, two storeys of walls (with
## door gaps where connections exist), a ceiling, wall torches, a chandelier, and a
## room-type prop for interactable rooms. Starts invisible (fog of war).
## The doors themselves are dungeon_door.gd, owned by dungeon_world.
## Visuals are VoxelGen kit pieces (assets/voxelgen/kit/, 2 m modules), drawn
## with one MultiMesh per group and file; collision stays as plain boxes under a
## single StaticBody3D (decision 2026-12-20: only VoxelGen art in the game).
## The furniture (RoomDressing) is one scene per piece, its boxes under a second body.
## When the room library is implemented, setup() will instance an authored .tscn instead.

const ROOM_SIZE   := 16.0
## Two kit storeys: wall_segment below, wall_upper above.
const WALL_HEIGHT := 6.0
const WALL_THICK  := 0.3
const DOOR_WIDTH  := 4.0
const DOOR_HEIGHT := 3.0
## Distance from room centre to the interactable prop — player must be within this to interact.
const INTERACT_RADIUS := 5.0

const KIT_DIR := "res://assets/voxelgen/kit/"
## Kit module width (floor tiles and wall segments are 2 m).
const KIT_STEP := 2.0
## Kit floor tiles are 0.25 m thick; this puts their level stones at the collision floor top.
const FLOOR_TILE_Y := -0.2 + StonePattern.RELIEF
## Half the kit wall thickness (0.5 m). Each room draws its wall row this far
## inside its own edge, so two rooms sharing an edge put their rows back to
## back instead of on top of each other (no z-fighting).
const KIT_WALL_HALF := 0.25
## Height of one kit storey (walls and pillars are 3 m).
const KIT_STOREY := 3.0
## A fight hides the walls and the ceiling the camera is this close to, or past.
const CUTAWAY_MARGIN := 0.4
## Group of the ceiling pieces, next to the wall sides "N", "S", "W", "E".
const CEILING := "C"
## The torches light a room, the chandelier only keeps its middle readable
## (docs/decisions/2026-12-31-stones-and-darker-rooms.md).
const TORCH_ENERGY := 2.4
const CHANDELIER_ENERGY := 2.6
## Drop of the chandelier's origin (its lowest point) below the ceiling.
const CHANDELIER_DROP := 1.59
## Half the kit pillar width (0.625 m).
const KIT_PILLAR_HALF := 0.3125
## Wall collision depth, measured inward from the room edge. It covers the kit
## row (0.5 m), the pillars (0.5625 m) and the torches (about 0.64 m), so the
## follow camera, kept on the room side of this collision, never ends up
## inside a wall mesh.
const WALL_COLLISION_DEPTH := 0.7

## Mesh of each kit piece, loaded once and shared by every room.
static var _kit_meshes: Dictionary = {}
## Scenes of the pieces, kept so that the next room does not read them again.
static var _kit_scenes: Dictionary = {}

## Exposed so dungeon_world can read it for minimap / interaction.
var room_id: String = ""

var _body:               StaticBody3D = null
var _rug:                Node3D       = null  ## null when the room has none
var _has_interactable:   bool         = false
var _interactable_local: Vector3      = Vector3.ZERO
## Footprint in grid cells (east/south extension from the origin cell).
var _footprint:          Vector2i     = Vector2i.ONE
## Local-space centre of the whole room — props anchor here.
var _prop_origin:        Vector3      = Vector3.ZERO
## Combat-cell markers by local cell — removed when the cell is cleared.
var _cell_markers:       Dictionary   = {}
## Group -> {kit piece name -> Array[Transform3D]} collected while building, turned
## into one MultiMeshInstance3D per group and kit file by _flush_kit(). Kept afterwards
## (small) so tests can check the layout without a rendering server. A group is what a
## fight hides together: "" (the floor, never hidden), a wall side ("N"), a corner
## ("NW", hidden with either of its sides) or CEILING.
var _kit_batches:        Dictionary   = {}
## Group -> Node3D holding its drawn pieces.
var _kit_groups:         Dictionary   = {}
## Invisible barrier + ward visual per locked doorway, keyed "side_offset".
var _door_barriers:      Dictionary   = {}
## door_specs this room was built with (see setup()).
var _door_specs:         Array        = []


## door_specs: Array of {side: String ("N"/"S"/"E"/"W"), offset: int} — which
## cell along that side carries the door. Empty falls back to offset 0 per
## connection side (correct for 1x1 rooms; dungeon_world always passes specs).
## wall_color: DungeonType theme colour. Unused since the VoxelGen kit walls
## carry their own palette; kept so callers need no change.
func setup(data: RoomData, door_specs: Array = [],
		_wall_color: Color = Color(0.32, 0.27, 0.23)) -> void:
	room_id = data.id
	_footprint = Vector2i(maxi(1, data.footprint.x), maxi(1, data.footprint.y))
	_prop_origin = Vector3(
		(_footprint.x - 1) * ROOM_SIZE * 0.5, 0.0, (_footprint.y - 1) * ROOM_SIZE * 0.5)
	_body = StaticBody3D.new()
	_body.input_ray_pickable = false  # a fight hides walls between the camera and its targets
	add_child(_body)
	_build_floor()
	var specs: Array = door_specs
	if specs.is_empty():
		var sides: Array = data.connections.keys()
		for i in range(sides.size()):
			specs.append({"side": str(sides[i]), "offset": 0})
	_door_specs = specs
	_build_walls(specs)
	_build_ceiling()
	_build_lights()
	_build_prop(data.room_type)
	_build_combat_cell_markers(data.combat_cells)
	_flush_kit()
	_build_dressing(data)
	visible = false


## The door_specs this room was built with — dungeon_world uses this to lock
## every doorway on an is_secret room at once (regardless of which side).
func get_door_specs() -> Array:
	return _door_specs


## Seals a doorway built by setup()'s door_specs: a physical barrier plus a
## translucent red "ward", seen from inside the room. Idempotent.
func lock_door(side: String, offset: int) -> void:
	var key: String = "%s_%d" % [side, offset]
	if _door_barriers.has(key):
		return
	var geo: Dictionary = door_gap_geometry(side, offset)
	var barrier := StaticBody3D.new()
	barrier.input_ray_pickable = false
	add_child(barrier)
	barrier.position = geo["pos"]

	var shape := BoxShape3D.new()
	shape.size = geo["size"]
	var col := CollisionShape3D.new()
	col.shape = shape
	barrier.add_child(col)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.7, 0.15, 0.15, 0.35)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.6, 0.1, 0.1)
	mat.emission_energy_multiplier = 0.6
	var mesh := BoxMesh.new()
	mesh.size = geo["size"]
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.mesh = mesh
	mesh_inst.material_override = mat
	barrier.add_child(mesh_inst)

	_door_barriers[key] = barrier


## Removes a barrier added by lock_door(). The room shows once its door is open.
func unlock_door(side: String, offset: int) -> void:
	var key: String = "%s_%d" % [side, offset]
	if not _door_barriers.has(key):
		return
	var barrier: Node = _door_barriers[key]
	if is_instance_valid(barrier):
		barrier.queue_free()
	_door_barriers.erase(key)


## Rect of a door gap built by _build_walls, in the room's own space, for the barrier
## above and the doors (dungeon_world.gd). Must mirror _add_wall_edge's door-gap math exactly.
func door_gap_geometry(side: String, offset: int) -> Dictionary:
	var half: float = ROOM_SIZE / 2.0
	var cy: float = DOOR_HEIGHT / 2.0
	match side:
		"N":
			return {"pos": Vector3(offset * ROOM_SIZE, cy, -half),
				"size": Vector3(DOOR_WIDTH, DOOR_HEIGHT, WALL_THICK)}
		"S":
			return {"pos": Vector3(offset * ROOM_SIZE, cy, (_footprint.y - 1) * ROOM_SIZE + half),
				"size": Vector3(DOOR_WIDTH, DOOR_HEIGHT, WALL_THICK)}
		"W":
			return {"pos": Vector3(-half, cy, offset * ROOM_SIZE),
				"size": Vector3(WALL_THICK, DOOR_HEIGHT, DOOR_WIDTH)}
		"E":
			return {"pos": Vector3((_footprint.x - 1) * ROOM_SIZE + half, cy, offset * ROOM_SIZE),
				"size": Vector3(WALL_THICK, DOOR_HEIGHT, DOOR_WIDTH)}
	return {"pos": Vector3.ZERO, "size": Vector3.ONE}


## Removes the enemy marker on a cleared combat cell.
func clear_cell_marker(cell: Vector2i) -> void:
	if _cell_markers.has(cell):
		var marker: Node = _cell_markers[cell]
		if is_instance_valid(marker):
			marker.queue_free()
		_cell_markers.erase(cell)


## Static enemy markers on uncleared combat cells — jagged emissive shards so
## the player can see danger tiles inside a large room before stepping on them.
func _build_combat_cell_markers(combat_cells: Array) -> void:
	for i in range(combat_cells.size()):
		var cc: DungeonCombatCellData = combat_cells[i]
		if not cc or cc.encounter_id.is_empty():
			continue
		var marker := Node3D.new()
		marker.position = Vector3(cc.cell.x * ROOM_SIZE, 0.0, cc.cell.y * ROOM_SIZE)
		add_child(marker)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.45, 0.08, 0.08)
		mat.emission_enabled = true
		mat.emission = Color(0.85, 0.15, 0.10)
		mat.emission_energy = 1.2
		var offsets: Array = [Vector3(-0.7, 0, 0.3), Vector3(0.5, 0, -0.5), Vector3(0.2, 0, 0.8)]
		var heights: Array = [1.1, 1.6, 0.8]
		for s in range(offsets.size()):
			var shard := MeshInstance3D.new()
			var prism := PrismMesh.new()
			prism.size = Vector3(0.5, heights[s], 0.5)
			shard.mesh = prism
			shard.material_override = mat
			shard.position = offsets[s] + Vector3(0, heights[s] * 0.5, 0)
			marker.add_child(shard)
		_cell_markers[cc.cell] = marker


func reveal() -> void:
	visible = true


# =============================================================
# Cutaway: what a fight hides so its camera sees the arena
# =============================================================

## Hides the walls and the ceiling that stand between `camera_pos` and the room. The
## fight's camera orbits further out and higher than the room.
func update_cutaway(camera_pos: Vector3) -> void:
	var hidden: String = hidden_sides(camera_pos - global_position, _footprint)
	for group in _kit_groups:
		var is_hidden: bool = false
		for letter in str(group):
			is_hidden = is_hidden or hidden.contains(letter)
		(_kit_groups[group] as Node3D).visible = not is_hidden


## False while the cutaway hides this wall ("N", "S", "W" or "E").
func is_side_shown(side: String) -> bool:
	return not _kit_groups.has(side) or (_kit_groups[side] as Node3D).visible


## Shows the whole room again.
func end_cutaway() -> void:
	for group in _kit_groups:
		(_kit_groups[group] as Node3D).visible = true


## Letters of the wall sides, and CEILING, that a camera at `local` (relative to the
## room's origin cell) is past or almost touches.
static func hidden_sides(local: Vector3, footprint: Vector2i) -> String:
	var inner: float = ROOM_SIZE / 2.0 - WALL_COLLISION_DEPTH - CUTAWAY_MARGIN
	var hidden: String = ""
	if local.z < -inner:
		hidden += "N"
	if local.z > (footprint.y - 1) * ROOM_SIZE + inner:
		hidden += "S"
	if local.x < -inner:
		hidden += "W"
	if local.x > (footprint.x - 1) * ROOM_SIZE + inner:
		hidden += "E"
	if local.y > WALL_HEIGHT - CUTAWAY_MARGIN:
		hidden += CEILING
	return hidden


## Returns true if this room has an interactable prop the player can activate.
func has_interactable() -> bool:
	return _has_interactable


## World-space position of the interactable prop centre.
## Returns a far-away point if this room has no interactable.
func interactable_world_position() -> Vector3:
	if not _has_interactable:
		return Vector3(99999.0, 99999.0, 99999.0)
	return global_position + _interactable_local


# =============================================================
# Props — one VoxelGen prop per interactable room type (assets/voxelgen/kit/).
# =============================================================

func _build_prop(room_type: int) -> void:
	match room_type:
		Enums.RoomType.EVENT:
			_prop_lectern()  # visual only — NOT interactable; events fire via the event system
		Enums.RoomType.SHOP:
			_prop_counter()
		Enums.RoomType.REST:
			_prop_bedroll()
		Enums.RoomType.CURE:
			_prop_basin()
		Enums.RoomType.SHRINE:
			_prop_altar()
		Enums.RoomType.VAULT:
			_prop_chest(Vector3.ZERO)
		Enums.RoomType.ITEM_DEAL:
			_prop_table()
		Enums.RoomType.CHALLENGE:
			_prop_banner()
		Enums.RoomType.CACHE:
			_prop_chest_pile()
		Enums.RoomType.PASSAGE:
			_prop_rune_disc()
		Enums.RoomType.NPC:
			_prop_campfire()
		_:
			pass  # ENTRANCE, EXIT, COMBAT, BOSS, JUNCTION — no prop


## Registers the prop's local-space centre and marks this room as interactable.
## Props anchor at the room centre (_prop_origin) — multi-cell rooms included.
func _register_interactable(local_pos: Vector3) -> void:
	_interactable_local = local_pos + _prop_origin
	_has_interactable   = true


# --- individual prop builders ---

func _prop_lectern() -> void:
	# VoxelGen lectern with an open book — EVENT room (visual only, not interactable).
	_add_kit_prop("lectern", Vector3.ZERO, 0.0)
	# _register_interactable intentionally NOT called — events fire via the event system


func _prop_counter() -> void:
	# VoxelGen merchant counter (scales, jars, coins) — SHOP room.
	_add_kit_prop("counter", Vector3.ZERO, 0.0)
	_register_interactable(Vector3(0.0, 0.0, 0.0))


func _prop_bedroll() -> void:
	# VoxelGen bedroll with a pillow and a rolled blanket — REST room.
	_add_kit_prop("bedroll", Vector3.ZERO, 0.0)
	_register_interactable(Vector3(0.0, 0.0, 0.0))


func _prop_basin() -> void:
	# VoxelGen stone basin of healing water — CURE room.
	_add_kit_prop("basin", Vector3.ZERO, 0.0)
	_register_interactable(Vector3(0.0, 0.0, 0.0))


func _prop_altar() -> void:
	# VoxelGen stone altar with a glowing orb and candles — SHRINE room.
	_add_kit_prop("altar", Vector3.ZERO, 0.0)
	_register_interactable(Vector3(0.0, 0.0, 0.0))


func _prop_chest(offset: Vector3) -> void:
	# VoxelGen chest — VAULT room.
	_add_kit_prop("chest_v2", offset, 0.0)
	_register_interactable(offset)


func _prop_table() -> void:
	# VoxelGen table with a skull, a potion and a small chest — ITEM_DEAL room.
	_add_kit_prop("item_table", Vector3.ZERO, 0.0)
	_register_interactable(Vector3(0.0, 0.0, 0.0))


func _prop_banner() -> void:
	# VoxelGen war banner on a stone base — CHALLENGE room.
	_add_kit_prop("banner", Vector3.ZERO, 0.0)
	_register_interactable(Vector3(0.0, 0.0, 0.0))


func _prop_chest_pile() -> void:
	# Chests and barrels — CACHE room.
	_add_kit_prop("chest_open", Vector3(-1.1, 0.0, -0.3), 0.3)
	_add_kit_prop("chest_v2", Vector3(0.5, 0.0, 0.4), -0.2)
	_add_kit_prop("barrel", Vector3(1.4, 0.0, -0.6), 0.0)
	_add_kit_prop("barrel", Vector3(1.9, 0.0, 0.1), 1.2)
	# Overwrite to set a single centre interactable point.
	_register_interactable(Vector3(0.0, 0.0, 0.0))


func _prop_rune_disc() -> void:
	# VoxelGen floor disc with glowing runes — PASSAGE room.
	_add_kit_prop("rune_disc", Vector3.ZERO, 0.0)
	_register_interactable(Vector3(0.0, 0.0, 0.0))


func _prop_campfire() -> void:
	# VoxelGen campfire (stone ring, logs, flames) with a warm light — NPC room.
	_add_kit_prop("campfire", Vector3.ZERO, 0.0)
	var light := FireLight.new()
	light.light_color = Color(1.0, 0.6, 0.3)
	light.strength = 1.6
	light.omni_range = 5.0
	light.position = Vector3(0.0, 0.6, 0.0) + _prop_origin
	add_child(light)
	_register_interactable(Vector3(0.0, 0.0, 0.0))


# =============================================================
# Geometry helpers
# =============================================================

## Furniture along the walls (RoomDressing): a scene per piece, hidden with its wall by a
## fight, and solid.
func _build_dressing(data: RoomData) -> void:
	var body := StaticBody3D.new()
	body.name = "Dressing"
	body.input_ray_pickable = false
	add_child(body)
	for it in RoomDressing.layout(data, _footprint, _door_specs):
		var packed: PackedScene = _kit_scene(it["piece"])
		if packed == null:
			continue
		var node: Node3D = packed.instantiate() as Node3D
		node.transform = it["at"]
		VoxelFlame.light_piece(str(it["piece"]), node)
		if it["piece"] == "rug":
			_rug = node
		(_kit_groups[it["side"]] as Node3D).add_child(node)
		var box: Vector3 = it["box"]
		if box == Vector3.ZERO:
			continue
		var shape := BoxShape3D.new()
		shape.size = box
		var col := CollisionShape3D.new()
		col.shape = shape
		col.transform = (it["at"] as Transform3D).translated_local(Vector3(0.0, box.y / 2.0, 0.0))
		body.add_child(col)


## What one walks on at a place of the world, for the sound of the steps.
func floor_kind_at(at: Vector3) -> StringName:
	if _rug == null:
		return Footsteps.STONE
	var on_rug: Vector3 = _rug.to_local(at).abs()
	var size: Vector3 = RoomDressing.SIZES["rug"]
	return Footsteps.RUG if on_rug.x < size.x / 2.0 and on_rug.z < size.z / 2.0 else Footsteps.STONE


func _build_floor() -> void:
	# collision: one thin box under the whole footprint
	_add_collision(_prop_origin,
		Vector3(_footprint.x * ROOM_SIZE, 0.1, _footprint.y * ROOM_SIZE))
	# visual: 2 m VoxelGen floor tiles
	var half := ROOM_SIZE / 2.0
	var tiles: int = int(ROOM_SIZE / KIT_STEP)
	for cx in range(_footprint.x):
		for cz in range(_footprint.y):
			for i in range(tiles):
				for j in range(tiles):
					var pos := Vector3(cx * ROOM_SIZE - half + (i + 0.5) * KIT_STEP, FLOOR_TILE_Y,
						cz * ROOM_SIZE - half + (j + 0.5) * KIT_STEP)
					_kit_at("", "floor_tile", pos, 0.0)


## Ceiling tiles over the whole footprint, with a chandelier in each cell. Its collision
## keeps the follow camera under it.
func _build_ceiling() -> void:
	_add_collision(_prop_origin + Vector3(0.0, WALL_HEIGHT + 0.1, 0.0),
		Vector3(_footprint.x * ROOM_SIZE, 0.2, _footprint.y * ROOM_SIZE))
	var half := ROOM_SIZE / 2.0
	var tiles: int = int(ROOM_SIZE / KIT_STEP)
	for cx in range(_footprint.x):
		for cz in range(_footprint.y):
			var cell := Vector3(cx * ROOM_SIZE, 0.0, cz * ROOM_SIZE)
			for i in range(tiles):
				for j in range(tiles):
					_kit_at(CEILING, "ceiling_tile", cell + Vector3(-half + (i + 0.5) * KIT_STEP,
						WALL_HEIGHT, -half + (j + 0.5) * KIT_STEP), 0.0)


## Builds perimeter walls cell-edge by cell-edge. A cell edge gets a door gap
## when door_specs contains {side, offset} for it.
func _build_walls(door_specs: Array) -> void:
	var half := ROOM_SIZE / 2.0
	for cx in range(_footprint.x):
		var x: float = cx * ROOM_SIZE
		_add_wall_edge(Vector3(x, 0, -half), true,
			_has_door(door_specs, "N", cx), 0.0, "N")
		_add_wall_edge(Vector3(x, 0, (_footprint.y - 1) * ROOM_SIZE + half), true,
			_has_door(door_specs, "S", cx), PI, "S")
	for cz in range(_footprint.y):
		var z: float = cz * ROOM_SIZE
		_add_wall_edge(Vector3(-half, 0, z), false,
			_has_door(door_specs, "W", cz), PI / 2.0, "W")
		_add_wall_edge(Vector3((_footprint.x - 1) * ROOM_SIZE + half, 0, z), false,
			_has_door(door_specs, "E", cz), -PI / 2.0, "E")
	# pillars hide the seams at the four outer corners
	var x0: float = -half
	var x1: float = (_footprint.x - 1) * ROOM_SIZE + half
	var z0: float = -half
	var z1: float = (_footprint.y - 1) * ROOM_SIZE + half
	# each corner gets its own small extra inset, so the pillars of two rooms
	# meeting at a corner never share a face plane (no z-fighting)
	var k: float = KIT_WALL_HALF
	_pillar_at("NW", Vector3(x0 + k, 0, z0 + k))
	_pillar_at("NE", Vector3(x1 - k - 0.01, 0, z0 + k + 0.01))
	_pillar_at("SW", Vector3(x0 + k + 0.02, 0, z1 - k - 0.02))
	_pillar_at("SE", Vector3(x1 - k - 0.03, 0, z1 - k - 0.03))


## A pillar over the two storeys.
func _pillar_at(group: String, pos: Vector3) -> void:
	_kit_at(group, "pillar", pos, 0.0)
	_kit_at(group, "pillar_top", pos + Vector3(0.0, KIT_STOREY, 0.0), 0.0)


static func _has_door(door_specs: Array, side: String, offset: int) -> bool:
	for i in range(door_specs.size()):
		var spec: Dictionary = door_specs[i]
		if str(spec.get("side", "")) == side and int(spec.get("offset", 0)) == offset:
			return true
	return false


## One cell-edge wall (length ROOM_SIZE) centred at `center`, running along X
## when along_x, else along Z. A door cuts a centred DOOR_WIDTH gap, framed by
## two pillars and closed above DOOR_HEIGHT. `facing` turns the kit pieces' front (+Z)
## into the room; `side` is the group the pieces are hidden with.
## Each edge also gets two torches on its inner face.
func _add_wall_edge(center: Vector3, along_x: bool, has_door: bool, facing: float,
		side: String) -> void:
	var seg := (ROOM_SIZE - DOOR_WIDTH) / 2.0
	var off := seg / 2.0 + DOOR_WIDTH / 2.0
	var cy  := WALL_HEIGHT / 2.0
	var pos := Vector3(center.x, cy, center.z)
	var axis := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	var inward := Vector3(sin(facing), 0, cos(facing))
	# collision: from the edge to WALL_COLLISION_DEPTH inside, matching the kit
	var d := WALL_COLLISION_DEPTH
	var thick := Vector3(ROOM_SIZE, WALL_HEIGHT, d) if along_x \
		else Vector3(d, WALL_HEIGHT, ROOM_SIZE)
	var seg_size := Vector3(seg, WALL_HEIGHT, d) if along_x \
		else Vector3(d, WALL_HEIGHT, seg)
	var col_pos := pos + inward * (d / 2.0)
	if has_door:
		_add_collision(col_pos - axis * off, seg_size)
		_add_collision(col_pos + axis * off, seg_size)
		var lintel: float = WALL_HEIGHT - DOOR_HEIGHT
		_add_collision(Vector3(col_pos.x, DOOR_HEIGHT + lintel / 2.0, col_pos.z),
			Vector3(DOOR_WIDTH, lintel, d) if along_x else Vector3(d, lintel, DOOR_WIDTH))
	else:
		_add_collision(col_pos, thick)
	# visual: 2 m wall segments just inside the edge, skipping the door slots; the
	# upper storey runs over the door
	var half := ROOM_SIZE / 2.0
	var row := Vector3(center.x, 0.0, center.z) + inward * KIT_WALL_HALF
	var slots: int = int(ROOM_SIZE / KIT_STEP)
	for i in range(slots):
		var t: float = -half + (i + 0.5) * KIT_STEP
		_kit_at(side, "wall_upper", row + axis * t + Vector3(0.0, KIT_STOREY, 0.0), facing)
		if has_door and absf(t) < DOOR_WIDTH / 2.0:
			continue
		_kit_at(side, "wall_segment", row + axis * t, facing)
	if has_door:
		# door frame pillars stand at the 4 m opening, nudged a few cm into it so
		# their jamb face is not coplanar with the wall end. The two rooms of a
		# shared doorway use different nudges so their pillars never share a face.
		var nudge: float = 0.02 if (facing > -0.1 and facing < PI / 2.0 + 0.1) else 0.04
		var frame: float = DOOR_WIDTH / 2.0 + KIT_PILLAR_HALF - nudge
		_pillar_at(side, row - axis * frame)
		_pillar_at(side, row + axis * frame)
	# two torches on the inner face, a quarter of the way from each end, each with its light
	var face: Vector3 = Vector3(center.x, 1.5, center.z) + inward * (2.0 * KIT_WALL_HALF)
	for end in [-1.0, 1.0]:
		var foot: Vector3 = face + axis * (end * ROOM_SIZE / 4.0)
		_kit_at(side, "torch", foot + inward * 0.11, facing)
		var light := FireLight.new()
		light.position = foot + inward * 0.5 + Vector3(0, 0.5, 0)
		light.light_color = Color(1.0, 0.62, 0.32)
		light.strength = TORCH_ENERGY
		# short range: the light must not reach far into the next room through the wall
		light.omni_range = 7.0
		add_child(light)


## One chandelier and its light per footprint cell so large rooms stay evenly lit.
func _build_lights() -> void:
	for cx in range(_footprint.x):
		for cz in range(_footprint.y):
			var light := OmniLight3D.new()
			var hang := Vector3(cx * ROOM_SIZE, WALL_HEIGHT - CHANDELIER_DROP, cz * ROOM_SIZE)
			_kit_at(CEILING, "chandelier", hang, 0.0)
			light.position = hang
			# reaches the corners of the cell, not the next room's far wall
			light.omni_range = 14.0
			light.light_energy = CHANDELIER_ENERGY
			light.light_color = Color(1.0, 0.85, 0.7)
			add_child(light)


## Collision box under the room's StaticBody3D (floors and walls); the
## visuals are kit pieces.
func _add_collision(pos: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = pos
	_body.add_child(col)


## Queues one instance of a kit piece in a group (drawn later by _flush_kit()).
func _kit_at(group: String, piece: String, pos: Vector3, rot_y: float) -> void:
	if not _kit_batches.has(group):
		_kit_batches[group] = {}
	var pieces: Dictionary = _kit_batches[group]
	if not pieces.has(piece):
		pieces[piece] = []
	(pieces[piece] as Array).append(Transform3D(Basis(Vector3.UP, rot_y), pos))


## Every queued transform of a kit piece, all groups together.
func kit_transforms(piece: String) -> Array:
	var all: Array = []
	for group in _kit_batches:
		all.append_array((_kit_batches[group] as Dictionary).get(piece, []))
	return all


## A kit piece placed as a room prop, relative to the room centre.
func _add_kit_prop(piece: String, pos: Vector3, rot_y: float) -> void:
	var packed: PackedScene = _kit_scene(piece)
	if packed == null:
		return
	var node: Node3D = packed.instantiate() as Node3D
	node.position = pos + _prop_origin
	node.rotation.y = rot_y
	VoxelFlame.light_piece(piece, node)
	SoundSpot.give_sound(piece, node)
	add_child(node)


## One MultiMeshInstance3D per file of the queued kit pieces, under one node per group.
func _flush_kit() -> void:
	for group in _kit_batches:
		var holder := Node3D.new()
		holder.name = "Kit_" + (str(group) if not str(group).is_empty() else "floor")
		add_child(holder)
		_kit_groups[group] = holder
		var pieces: Dictionary = _kit_batches[group]
		for piece in pieces:
			var by_file: Dictionary = StonePattern.split(str(piece), pieces[piece], position)
			for file in by_file:
				var mesh: Mesh = kit_mesh(file)
				if mesh:
					holder.add_child(_make_multimesh(str(file), mesh, by_file[file]))


static func _make_multimesh(piece: String, mesh: Mesh, xforms: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	var inst := MultiMeshInstance3D.new()
	inst.name = piece
	inst.multimesh = mm
	return inst


## The single mesh of a kit piece (floor, wall, pillar, torch, door leaf), cached.
static func kit_mesh(piece: String) -> Mesh:
	if _kit_meshes.has(piece):
		return _kit_meshes[piece]
	var mesh: Mesh = null
	var packed: PackedScene = _kit_scene(piece)
	if packed:
		var node: Node = packed.instantiate()
		var found: Array[Node] = node.find_children("*", "MeshInstance3D", true, false)
		if not found.is_empty():
			mesh = VoxelFlame.light_mesh(piece, (found[0] as MeshInstance3D).mesh)
		node.free()
	_kit_meshes[piece] = mesh
	return mesh


static func _kit_scene(piece: String) -> PackedScene:
	if _kit_scenes.has(piece):
		return _kit_scenes[piece]
	var path: String = KIT_DIR + piece + ".glb"
	if piece == "crates":  # shared with the village
		path = "res://assets/voxelgen/village/crates.glb"
	if not ResourceLoader.exists(path):
		DebugLogger.log_warn("missing kit piece: %s" % path, "RoomInstance")
		return null
	_kit_scenes[piece] = load(path) as PackedScene
	return _kit_scenes[piece]
