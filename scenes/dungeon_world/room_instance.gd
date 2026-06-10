extends Node3D
## One room in the 3D dungeon world. Procedurally builds floor, walls (with door gaps
## where connections exist), and a ceiling light. Starts invisible (fog of war).
## All geometry lives inside a single StaticBody3D so walls block the player.
## Walls use dungeon_wall.gdshader, which reads the global "dungeon_player_pos" param
## to fade their alpha when the player is nearby.

const ROOM_SIZE   := 24.0
const WALL_HEIGHT := 3.0
const WALL_THICK  := 0.3
const DOOR_WIDTH  := 4.0

const _WallShader := preload("res://assets/shaders/dungeon_wall.gdshader")

## Exposed so DungeonWorldController can read it.
var room_id: String = ""

var _body: StaticBody3D = null


func setup(data: RoomData) -> void:
	room_id = data.id
	_body = StaticBody3D.new()
	add_child(_body)
	_build_floor()
	_build_walls(data.connections)
	_build_light()
	visible = false


func reveal() -> void:
	visible = true


# --- geometry ---

func _build_floor() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.20, 0.18, 0.15)
	_add_piece(Vector3.ZERO, Vector3(ROOM_SIZE, 0.1, ROOM_SIZE), mat)


func _build_walls(connections: Dictionary) -> void:
	# Two materials so the top face of each wall uses the correct occlusion axis.
	# Deriving axis from face normals fails for top faces (normal = +Y, no X/Z component).
	var z_mat := ShaderMaterial.new()   # N and S walls — check dz
	z_mat.shader = _WallShader
	z_mat.set_shader_parameter("albedo", Color(0.32, 0.27, 0.23, 1.0))
	z_mat.set_shader_parameter("wall_is_z_axis", 1.0)
	var x_mat := ShaderMaterial.new()   # E and W walls — check dx
	x_mat.shader = _WallShader
	x_mat.set_shader_parameter("albedo", Color(0.32, 0.27, 0.23, 1.0))
	x_mat.set_shader_parameter("wall_is_z_axis", 0.0)
	_build_wall_side("N", connections.has("N"), z_mat)
	_build_wall_side("S", connections.has("S"), z_mat)
	_build_wall_side("E", connections.has("E"), x_mat)
	_build_wall_side("W", connections.has("W"), x_mat)


func _build_wall_side(dir: String, has_door: bool, mat: Material) -> void:
	var half := ROOM_SIZE / 2.0
	var seg  := (ROOM_SIZE - DOOR_WIDTH) / 2.0  # 10.0 — each side segment
	var off  := seg / 2.0 + DOOR_WIDTH / 2.0    # 7.0 — segment center from room center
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
	light.omni_range = 22.0
	light.light_energy = 2.5
	add_child(light)


# --- helpers ---

## Adds a box piece: MeshInstance3D (visual) + CollisionShape3D (physics), both under _body.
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
