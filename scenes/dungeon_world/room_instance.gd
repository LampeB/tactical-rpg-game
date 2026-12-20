extends Node3D
## One room in the 3D dungeon world. Procedurally builds floor, walls (with door gaps
## where connections exist), a ceiling light, and a room-type prop for interactable rooms.
## Starts invisible (fog of war). All collision geometry lives under a single StaticBody3D.
## Walls use dungeon_wall.gdshader which reads the global "dungeon_player_pos" param
## to fade their alpha when the player is nearby.
## When the room library is implemented, setup() will instance an authored .tscn instead.

const ROOM_SIZE   := 24.0
const WALL_HEIGHT := 3.0
const WALL_THICK  := 0.3
const DOOR_WIDTH  := 4.0
## Distance from room centre to the interactable prop — player must be within this to interact.
const INTERACT_RADIUS := 5.0

const _WallShader := preload("res://assets/shaders/dungeon_wall.gdshader")

## Dark floor tints per RoomType — subtle hue shifts for in-editor/testing clarity.
## Index matches Enums.RoomType order (0 = ENTRANCE … 15 = NPC).
const FLOOR_COLORS := [
	Color(0.18, 0.23, 0.16), # 0  ENTRANCE  — muted green
	Color(0.24, 0.19, 0.13), # 1  EXIT      — warm amber
	Color(0.26, 0.14, 0.13), # 2  COMBAT    — dark red
	Color(0.20, 0.10, 0.10), # 3  BOSS      — deep crimson
	Color(0.14, 0.17, 0.26), # 4  EVENT     — steel blue
	Color(0.18, 0.18, 0.18), # 5  JUNCTION  — neutral grey
	Color(0.20, 0.15, 0.24), # 6  SHOP      — muted purple
	Color(0.14, 0.19, 0.25), # 7  REST      — slate blue
	Color(0.13, 0.22, 0.20), # 8  CURE      — dark teal
	Color(0.24, 0.21, 0.11), # 9  SHRINE    — dull gold
	Color(0.26, 0.23, 0.09), # 10 VAULT     — bright gold
	Color(0.20, 0.13, 0.23), # 11 ITEM_DEAL — dark violet
	Color(0.26, 0.17, 0.10), # 12 CHALLENGE — burnt orange
	Color(0.23, 0.19, 0.11), # 13 CACHE     — bronze
	Color(0.13, 0.18, 0.28), # 14 PASSAGE   — deep sky blue
	Color(0.24, 0.15, 0.18), # 15 NPC       — dusty rose
	]

## Exposed so dungeon_world can read it for minimap / interaction.
var room_id: String = ""

var _body:               StaticBody3D = null
var _has_interactable:   bool         = false
var _interactable_local: Vector3      = Vector3.ZERO
## Footprint in grid cells (east/south extension from the origin cell).
var _footprint:          Vector2i     = Vector2i.ONE
## Local-space centre of the whole room — props anchor here.
var _prop_origin:        Vector3      = Vector3.ZERO
## Combat-cell markers by local cell — removed when the cell is cleared.
var _cell_markers:       Dictionary   = {}
## Wall albedo from the dungeon's type theme.
var _wall_color:         Color        = Color(0.32, 0.27, 0.23)
## Invisible barrier + ward visual per locked doorway, keyed "side_offset".
var _door_barriers:      Dictionary   = {}
## door_specs this room was built with (see setup()).
var _door_specs:         Array        = []


## door_specs: Array of {side: String ("N"/"S"/"E"/"W"), offset: int} — which
## cell along that side carries the door. Empty falls back to offset 0 per
## connection side (correct for 1x1 rooms; dungeon_world always passes specs).
## wall_color: DungeonType theme albedo for the wall shader.
func setup(data: RoomData, door_specs: Array = [],
		wall_color: Color = Color(0.32, 0.27, 0.23)) -> void:
	_wall_color = wall_color
	room_id = data.id
	_footprint = Vector2i(maxi(1, data.footprint.x), maxi(1, data.footprint.y))
	_prop_origin = Vector3(
		(_footprint.x - 1) * ROOM_SIZE * 0.5, 0.0, (_footprint.y - 1) * ROOM_SIZE * 0.5)
	_body = StaticBody3D.new()
	add_child(_body)
	var idx: int = data.room_type
	var floor_color: Color = FLOOR_COLORS[idx] if idx >= 0 and idx < FLOOR_COLORS.size() \
		else Color(0.20, 0.18, 0.15)
	_build_floor(floor_color)
	var specs: Array = door_specs
	if specs.is_empty():
		var sides: Array = data.connections.keys()
		for i in range(sides.size()):
			specs.append({"side": str(sides[i]), "offset": 0})
	_door_specs = specs
	_build_walls(specs)
	_build_lights()
	_build_prop(data.room_type)
	_build_combat_cell_markers(data.combat_cells)
	visible = false


## The door_specs this room was built with — dungeon_world uses this to lock
## every doorway on an is_secret room at once (regardless of which side).
func get_door_specs() -> Array:
	return _door_specs


## Seals a doorway built by setup()'s door_specs: an invisible physical
## barrier plus a translucent red "ward" so the player sees it's blocked
## rather than walking into thin air. Idempotent.
func lock_door(side: String, offset: int) -> void:
	var key: String = "%s_%d" % [side, offset]
	if _door_barriers.has(key):
		return
	var geo: Dictionary = _door_gap_geometry(side, offset)
	var barrier := StaticBody3D.new()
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


## Removes a barrier added by lock_door(). Fog-of-war reveal is untouched —
## the room only becomes visible once the player actually walks in.
func unlock_door(side: String, offset: int) -> void:
	var key: String = "%s_%d" % [side, offset]
	if not _door_barriers.has(key):
		return
	var barrier: Node = _door_barriers[key]
	if is_instance_valid(barrier):
		barrier.queue_free()
	_door_barriers.erase(key)


## World-space rect of a door gap built by _build_walls, for the barrier
## above. Must mirror _add_wall_edge's door-gap math exactly.
func _door_gap_geometry(side: String, offset: int) -> Dictionary:
	var half: float = ROOM_SIZE / 2.0
	var cy: float = WALL_HEIGHT / 2.0
	match side:
		"N":
			return {"pos": Vector3(offset * ROOM_SIZE, cy, -half),
				"size": Vector3(DOOR_WIDTH, WALL_HEIGHT, WALL_THICK)}
		"S":
			return {"pos": Vector3(offset * ROOM_SIZE, cy, (_footprint.y - 1) * ROOM_SIZE + half),
				"size": Vector3(DOOR_WIDTH, WALL_HEIGHT, WALL_THICK)}
		"W":
			return {"pos": Vector3(-half, cy, offset * ROOM_SIZE),
				"size": Vector3(WALL_THICK, WALL_HEIGHT, DOOR_WIDTH)}
		"E":
			return {"pos": Vector3((_footprint.x - 1) * ROOM_SIZE + half, cy, offset * ROOM_SIZE),
				"size": Vector3(WALL_THICK, WALL_HEIGHT, DOOR_WIDTH)}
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
# Props — one placeholder per interactable room type.
# Replaced by authored .tscn scenes when the room library exists.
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
	# Tall thin pedestal with a flat-top book board — EVENT room (visual only, not interactable).
	var mat := _prop_mat(Color(0.45, 0.38, 0.28))
	_add_prop(Vector3(0.0, 0.55, 0.0), Vector3(0.3, 1.1, 0.5), mat)  # stand
	_add_prop(Vector3(0.0, 1.15, 0.0), Vector3(0.7, 0.06, 0.55), mat)  # reading surface
	# _register_interactable intentionally NOT called — events fire via the event system


func _prop_counter() -> void:
	# Wide wooden counter — SHOP room.
	var mat := _prop_mat(Color(0.48, 0.32, 0.55))
	_add_prop(Vector3(0.0, 0.45, 0.0), Vector3(2.2, 0.9, 0.8), mat)
	_add_prop(Vector3(0.0, 0.92, 0.0), Vector3(2.4, 0.06, 1.0), mat)  # counter top
	_register_interactable(Vector3(0.0, 0.0, 0.0))


func _prop_bedroll() -> void:
	# Flat bedroll on the floor — REST room.
	var mat_roll := _prop_mat(Color(0.38, 0.32, 0.50))
	var mat_pill := _prop_mat(Color(0.55, 0.48, 0.65))
	_add_prop(Vector3(0.0,  0.06, 0.1),  Vector3(1.6, 0.12, 0.85), mat_roll)  # mat
	_add_prop(Vector3(0.0,  0.14, -0.55), Vector3(0.7, 0.25, 0.25), mat_pill)  # pillow
	_register_interactable(Vector3(0.0, 0.0, 0.0))


func _prop_basin() -> void:
	# Stone basin — CURE room.
	var mat := _prop_mat(Color(0.25, 0.60, 0.55))
	var mesh := CylinderMesh.new()
	mesh.top_radius    = 0.65
	mesh.bottom_radius = 0.55
	mesh.height        = 0.5
	_add_prop_mesh(Vector3(0.0, 0.55, 0.0), mesh, mat)
	_add_prop(Vector3(0.0, 0.25, 0.0), Vector3(0.5, 0.5, 0.5), mat)  # base
	_register_interactable(Vector3(0.0, 0.0, 0.0))


func _prop_altar() -> void:
	# Stone altar pedestal + glowing sphere — SHRINE room.
	var mat_stone := _prop_mat(Color(0.55, 0.48, 0.25))
	var mat_glow  := _prop_mat(Color(1.0, 0.92, 0.45))
	mat_glow.emission_enabled = true
	mat_glow.emission         = Color(1.0, 0.85, 0.3)
	mat_glow.emission_energy  = 1.5
	_add_prop(Vector3(0.0, 0.5, 0.0),  Vector3(1.3, 1.0, 1.3), mat_stone)  # body
	_add_prop(Vector3(0.0, 1.05, 0.0), Vector3(1.5, 0.12, 1.5), mat_stone)  # top slab
	var sphere := SphereMesh.new()
	sphere.radius = 0.28
	sphere.height = 0.56
	_add_prop_mesh(Vector3(0.0, 1.4, 0.0), sphere, mat_glow)
	_register_interactable(Vector3(0.0, 0.0, 0.0))


func _prop_chest(offset: Vector3) -> void:
	# Wooden chest — VAULT / individual cache chest.
	var mat_body := _prop_mat(Color(0.55, 0.40, 0.18))
	var mat_lid  := _prop_mat(Color(0.65, 0.50, 0.22))
	var mat_lock := _prop_mat(Color(0.75, 0.68, 0.25))
	_add_prop(offset + Vector3(0.0, 0.32, 0.0), Vector3(1.0, 0.64, 0.7), mat_body)
	_add_prop(offset + Vector3(0.0, 0.68, 0.0), Vector3(1.0, 0.14, 0.72), mat_lid)
	_add_prop(offset + Vector3(0.0, 0.56, 0.0), Vector3(0.18, 0.18, 0.75), mat_lock)
	_register_interactable(offset)


func _prop_table() -> void:
	# Low table with mysterious items on top — ITEM_DEAL room.
	var mat_wood := _prop_mat(Color(0.35, 0.20, 0.42))
	var mat_item := _prop_mat(Color(0.80, 0.70, 0.90))
	_add_prop(Vector3(0.0, 0.42, 0.0), Vector3(2.0, 0.84, 0.9), mat_wood)
	_add_prop(Vector3(0.0, 0.88, 0.0), Vector3(2.2, 0.06, 1.0), mat_wood)  # top
	# Small items on the table surface.
	_add_prop(Vector3(-0.5, 1.05, 0.0), Vector3(0.22, 0.22, 0.22), mat_item)
	_add_prop(Vector3( 0.3, 1.10, 0.0), Vector3(0.18, 0.28, 0.18), mat_item)
	_register_interactable(Vector3(0.0, 0.0, 0.0))


func _prop_banner() -> void:
	# War standard / trophy pole — CHALLENGE room.
	var mat_pole   := _prop_mat(Color(0.45, 0.35, 0.20))
	var mat_banner := _prop_mat(Color(0.82, 0.38, 0.12))
	var cyl := CylinderMesh.new()
	cyl.top_radius    = 0.07
	cyl.bottom_radius = 0.07
	cyl.height        = 2.6
	_add_prop_mesh(Vector3(0.0, 1.3, 0.0), cyl, mat_pole)
	_add_prop(Vector3(0.0, 0.12, 0.0), Vector3(0.5, 0.24, 0.5), mat_pole)  # base
	_add_prop(Vector3(0.35, 2.3, 0.0), Vector3(0.72, 0.48, 0.06), mat_banner)  # flag
	_register_interactable(Vector3(0.0, 0.0, 0.0))


func _prop_chest_pile() -> void:
	# Three chests at slight offsets — CACHE room.
	_prop_chest(Vector3(-1.1, 0.0, -0.3))
	_prop_chest(Vector3( 0.5, 0.0,  0.4))
	_prop_chest(Vector3( 1.0, 0.0, -0.5))
	# Overwrite to set a single centre interactable point.
	_register_interactable(Vector3(0.0, 0.0, 0.0))


func _prop_rune_disc() -> void:
	# Glowing floor rune — PASSAGE room.
	var mat := _prop_mat(Color(0.35, 0.70, 1.0))
	mat.emission_enabled = true
	mat.emission         = Color(0.3, 0.6, 1.0)
	mat.emission_energy  = 1.2
	var disc := CylinderMesh.new()
	disc.top_radius    = 1.6
	disc.bottom_radius = 1.6
	disc.height        = 0.06
	_add_prop_mesh(Vector3(0.0, 0.05, 0.0), disc, mat)
	# Inner ring.
	var inner := CylinderMesh.new()
	inner.top_radius    = 0.9
	inner.bottom_radius = 0.9
	inner.height        = 0.07
	_add_prop_mesh(Vector3(0.0, 0.055, 0.0), inner, mat)
	_register_interactable(Vector3(0.0, 0.0, 0.0))


func _prop_campfire() -> void:
	# Small campfire with glowing flame sphere — NPC room.
	var mat_stone := _prop_mat(Color(0.35, 0.33, 0.30))
	var mat_flame := _prop_mat(Color(1.0, 0.55, 0.10))
	mat_flame.emission_enabled = true
	mat_flame.emission         = Color(1.0, 0.4, 0.05)
	mat_flame.emission_energy  = 2.0
	var log_cyl := CylinderMesh.new()
	log_cyl.top_radius    = 0.32
	log_cyl.bottom_radius = 0.32
	log_cyl.height        = 0.18
	_add_prop_mesh(Vector3(0.0, 0.09, 0.0), log_cyl, mat_stone)
	var flame := SphereMesh.new()
	flame.radius = 0.22
	flame.height = 0.44
	_add_prop_mesh(Vector3(0.0, 0.44, 0.0), flame, mat_flame)
	_register_interactable(Vector3(0.0, 0.0, 0.0))


# =============================================================
# Geometry helpers
# =============================================================

func _build_floor(color: Color) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	_add_piece(_prop_origin,
		Vector3(_footprint.x * ROOM_SIZE, 0.1, _footprint.y * ROOM_SIZE), mat)


## Builds perimeter walls cell-edge by cell-edge. A cell edge gets a door gap
## when door_specs contains {side, offset} for it.
func _build_walls(door_specs: Array) -> void:
	var z_mat := ShaderMaterial.new()
	z_mat.shader = _WallShader
	z_mat.set_shader_parameter("albedo", Color(_wall_color, 1.0))
	z_mat.set_shader_parameter("wall_is_z_axis", 1.0)
	var x_mat := ShaderMaterial.new()
	x_mat.shader = _WallShader
	x_mat.set_shader_parameter("albedo", Color(_wall_color, 1.0))
	x_mat.set_shader_parameter("wall_is_z_axis", 0.0)
	var half := ROOM_SIZE / 2.0
	for cx in range(_footprint.x):
		var x: float = cx * ROOM_SIZE
		_add_wall_edge(Vector3(x, 0, -half), true,
			_has_door(door_specs, "N", cx), z_mat)
		_add_wall_edge(Vector3(x, 0, (_footprint.y - 1) * ROOM_SIZE + half), true,
			_has_door(door_specs, "S", cx), z_mat)
	for cz in range(_footprint.y):
		var z: float = cz * ROOM_SIZE
		_add_wall_edge(Vector3(-half, 0, z), false,
			_has_door(door_specs, "W", cz), x_mat)
		_add_wall_edge(Vector3((_footprint.x - 1) * ROOM_SIZE + half, 0, z), false,
			_has_door(door_specs, "E", cz), x_mat)


static func _has_door(door_specs: Array, side: String, offset: int) -> bool:
	for i in range(door_specs.size()):
		var spec: Dictionary = door_specs[i]
		if str(spec.get("side", "")) == side and int(spec.get("offset", 0)) == offset:
			return true
	return false


## One cell-edge wall (length ROOM_SIZE) centred at `center`, running along X
## when along_x, else along Z. A door cuts a centred DOOR_WIDTH gap.
func _add_wall_edge(center: Vector3, along_x: bool, has_door: bool, mat: Material) -> void:
	var seg := (ROOM_SIZE - DOOR_WIDTH) / 2.0
	var off := seg / 2.0 + DOOR_WIDTH / 2.0
	var cy  := WALL_HEIGHT / 2.0
	var pos := Vector3(center.x, cy, center.z)
	if along_x:
		if has_door:
			_add_piece(pos + Vector3(-off, 0, 0), Vector3(seg, WALL_HEIGHT, WALL_THICK), mat)
			_add_piece(pos + Vector3(off, 0, 0), Vector3(seg, WALL_HEIGHT, WALL_THICK), mat)
		else:
			_add_piece(pos, Vector3(ROOM_SIZE, WALL_HEIGHT, WALL_THICK), mat)
	else:
		if has_door:
			_add_piece(pos + Vector3(0, 0, -off), Vector3(WALL_THICK, WALL_HEIGHT, seg), mat)
			_add_piece(pos + Vector3(0, 0, off), Vector3(WALL_THICK, WALL_HEIGHT, seg), mat)
		else:
			_add_piece(pos, Vector3(WALL_THICK, WALL_HEIGHT, ROOM_SIZE), mat)


## One ceiling light per footprint cell so large rooms stay evenly lit.
func _build_lights() -> void:
	for cx in range(_footprint.x):
		for cz in range(_footprint.y):
			var light := OmniLight3D.new()
			light.position = Vector3(cx * ROOM_SIZE, WALL_HEIGHT - 0.3, cz * ROOM_SIZE)
			light.omni_range = 30.0
			light.light_energy = 12.0
			add_child(light)


## Box piece with collision — used for floors and walls.
func _add_piece(pos: Vector3, size: Vector3, mat: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = pos
	_body.add_child(inst)
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = pos
	_body.add_child(col)


## Box visual only — no collision. Used for room props.
func _add_prop(pos: Vector3, size: Vector3, mat: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = pos + _prop_origin
	add_child(inst)


## Arbitrary mesh visual — no collision. Used for cylinders, spheres, etc.
func _add_prop_mesh(pos: Vector3, mesh: Mesh, mat: Material) -> void:
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = pos + _prop_origin
	add_child(inst)


func _prop_mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	return mat
