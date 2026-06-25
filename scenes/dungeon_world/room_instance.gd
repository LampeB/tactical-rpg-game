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


func setup(data: RoomData) -> void:
	room_id = data.id
	_body = StaticBody3D.new()
	add_child(_body)
	var idx: int = data.room_type
	var floor_color: Color = FLOOR_COLORS[idx] if idx >= 0 and idx < FLOOR_COLORS.size() \
		else Color(0.20, 0.18, 0.15)
	_build_floor(floor_color)
	_build_walls(data.connections)
	_build_light()
	_build_prop(data.room_type)
	visible = false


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
func _register_interactable(local_pos: Vector3) -> void:
	_interactable_local = local_pos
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
	_add_piece(Vector3.ZERO, Vector3(ROOM_SIZE, 0.1, ROOM_SIZE), mat)


func _build_walls(connections: Dictionary) -> void:
	var z_mat := ShaderMaterial.new()
	z_mat.shader = _WallShader
	z_mat.set_shader_parameter("albedo", Color(0.32, 0.27, 0.23, 1.0))
	z_mat.set_shader_parameter("wall_is_z_axis", 1.0)
	var x_mat := ShaderMaterial.new()
	x_mat.shader = _WallShader
	x_mat.set_shader_parameter("albedo", Color(0.32, 0.27, 0.23, 1.0))
	x_mat.set_shader_parameter("wall_is_z_axis", 0.0)
	_build_wall_side("N", connections.has("N"), z_mat)
	_build_wall_side("S", connections.has("S"), z_mat)
	_build_wall_side("E", connections.has("E"), x_mat)
	_build_wall_side("W", connections.has("W"), x_mat)


func _build_wall_side(dir: String, has_door: bool, mat: Material) -> void:
	var half := ROOM_SIZE / 2.0
	var seg  := (ROOM_SIZE - DOOR_WIDTH) / 2.0
	var off  := seg / 2.0 + DOOR_WIDTH / 2.0
	var cy   := WALL_HEIGHT / 2.0
	match dir:
		"N":
			if has_door:
				_add_piece(Vector3(-off, cy, -half), Vector3(seg, WALL_HEIGHT, WALL_THICK), mat)
				_add_piece(Vector3( off, cy, -half), Vector3(seg, WALL_HEIGHT, WALL_THICK), mat)
			else:
				_add_piece(Vector3(0.0, cy, -half), Vector3(ROOM_SIZE, WALL_HEIGHT, WALL_THICK), mat)
		"S":
			if has_door:
				_add_piece(Vector3(-off, cy, half), Vector3(seg, WALL_HEIGHT, WALL_THICK), mat)
				_add_piece(Vector3( off, cy, half), Vector3(seg, WALL_HEIGHT, WALL_THICK), mat)
			else:
				_add_piece(Vector3(0.0, cy, half), Vector3(ROOM_SIZE, WALL_HEIGHT, WALL_THICK), mat)
		"E":
			if has_door:
				_add_piece(Vector3(half, cy, -off), Vector3(WALL_THICK, WALL_HEIGHT, seg), mat)
				_add_piece(Vector3(half, cy,  off), Vector3(WALL_THICK, WALL_HEIGHT, seg), mat)
			else:
				_add_piece(Vector3(half, cy, 0.0), Vector3(WALL_THICK, WALL_HEIGHT, ROOM_SIZE), mat)
		"W":
			if has_door:
				_add_piece(Vector3(-half, cy, -off), Vector3(WALL_THICK, WALL_HEIGHT, seg), mat)
				_add_piece(Vector3(-half, cy,  off), Vector3(WALL_THICK, WALL_HEIGHT, seg), mat)
			else:
				_add_piece(Vector3(-half, cy, 0.0), Vector3(WALL_THICK, WALL_HEIGHT, ROOM_SIZE), mat)


func _build_light() -> void:
	var light := OmniLight3D.new()
	light.position = Vector3(0.0, WALL_HEIGHT - 0.3, 0.0)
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
	inst.position = pos
	add_child(inst)


## Arbitrary mesh visual — no collision. Used for cylinders, spheres, etc.
func _add_prop_mesh(pos: Vector3, mesh: Mesh, mat: Material) -> void:
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = pos
	add_child(inst)


func _prop_mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	return mat
