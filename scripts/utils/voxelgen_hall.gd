class_name VoxelGenHall
extends RefCounted
## The battle background built from VoxelGen kit pieces: a pillared stone hall
## with arches, torches, chandeliers, chests and barrels. Replaces the former
## forest clearing (decision 2026-12-20: only VoxelGen art in the game).
## Pieces are 2 m kit modules in assets/voxelgen/kit/.

const KIT_DIR := "res://assets/voxelgen/kit/"
const HALF_X := 12.0
const HALF_Z := 8.0
const WALL_H := 3.0


## Sets the hall as the background of the next battle scene.
static func preload_as_battle_background() -> void:
	GameManager.preloaded_battle_bg = build()
	GameManager.preloaded_battle_arena_center = MissionLauncher.BATTLE_ARENA_CENTER
	GameManager.preloaded_battle_arena_rotation = 0.0


## Builds the hall, centred on the battle arena.
static func build() -> Node3D:
	var scenes: Dictionary = {}
	var hall := Node3D.new()
	hall.name = "BattleBackground"
	hall.position = MissionLauncher.BATTLE_ARENA_CENTER
	var xs: Array[float] = _steps(HALF_X)
	var zs: Array[float] = _steps(HALF_Z)
	var top: float = 2.0 * WALL_H
	for x in xs:
		for z in zs:
			_spawn(scenes, hall, "floor_tile", Vector3(x, -0.25 + StonePattern.RELIEF, z))
			_spawn(scenes, hall, "ceiling_tile", Vector3(x, top, z))
	var wx: float = HALF_X + 0.25
	var wz: float = HALF_Z + 0.25
	for row in 2:
		var y: float = row * WALL_H
		var seg: String = "wall_segment" if row == 0 else "wall_upper"
		for x in xs:
			var arch: bool = row == 0 and absf(x) < 1.5
			_spawn(scenes, hall, "wall_arch" if arch else seg, Vector3(x, y, -wz), 0.0)
			_spawn(scenes, hall, "wall_arch" if arch else seg, Vector3(x, y, wz), PI)
		for z in zs:
			var arch_z: bool = row == 0 and absf(z) < 1.5
			_spawn(scenes, hall, "wall_arch" if arch_z else seg, Vector3(-wx, y, z), PI / 2)
			_spawn(scenes, hall, "wall_arch" if arch_z else seg, Vector3(wx, y, z), -PI / 2)
	# dark recesses behind the four doorways
	var recess_mat := StandardMaterial3D.new()
	recess_mat.albedo_color = Color(0.02, 0.02, 0.025)
	var recesses: Array = [
		[Vector3(0, 1.6, -wz - 0.45), Vector3(3.2, 3.4, 0.3)],
		[Vector3(0, 1.6, wz + 0.45), Vector3(3.2, 3.4, 0.3)],
		[Vector3(-wx - 0.45, 1.6, 0), Vector3(0.3, 3.4, 3.2)],
		[Vector3(wx + 0.45, 1.6, 0), Vector3(0.3, 3.4, 3.2)],
	]
	for spot in recesses:
		var box := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = spot[1]
		bm.material = recess_mat
		box.mesh = bm
		box.position = spot[0]
		hall.add_child(box)
	# two rows of pillars framing the fight, torches on their inner face
	for px in [-9.0, -4.5, 0.0, 4.5, 9.0]:
		for pz in [-6.5, 6.5]:
			_spawn(scenes, hall, "pillar", Vector3(px, 0, pz))
			_spawn(scenes, hall, "pillar_top", Vector3(px, WALL_H, pz))
			var face: float = 1.0 if pz < 0.0 else -1.0
			_torch(scenes, hall, Vector3(px, 1.6, pz + face * 0.31), 0.0 if face > 0.0 else PI, false)
	for tx in [-10.0, -6.0, -2.0, 2.0, 6.0, 10.0]:
		_torch(scenes, hall, Vector3(tx, 1.35, -HALF_Z), 0.0, true)
		_torch(scenes, hall, Vector3(tx, 1.35, HALF_Z), PI, true)
	for cx in [-6.0, 0.0, 6.0]:
		_spawn(scenes, hall, "chandelier", Vector3(cx, top - 1.6, 0.0))
		var light := OmniLight3D.new()
		light.position = Vector3(cx, top - 1.1, 0.0)
		light.light_color = Color(1.0, 0.72, 0.45)
		light.light_energy = 1.6
		light.omni_range = 11.0
		light.omni_attenuation = 1.3
		light.shadow_enabled = true
		hall.add_child(light)
	# props in the corners
	_spawn(scenes, hall, "chest_open", Vector3(HALF_X - 0.6, 0, -3.0), -PI / 2)
	_spawn(scenes, hall, "chest_v2", Vector3(HALF_X - 0.6, 0, 3.0), -PI / 2)
	_spawn(scenes, hall, "barrel", Vector3(-HALF_X + 0.6, 0, -6.6), 0.3)
	_spawn(scenes, hall, "barrel", Vector3(-HALF_X + 0.6, 0, -5.8), 1.1)
	_spawn(scenes, hall, "barrel", Vector3(-HALF_X + 1.3, 0, -6.2), 2.0)
	return hall


## Kit piece instance, or null (with a warning) if the piece is missing.
static func instance(scenes: Dictionary, piece: String) -> Node3D:
	if not scenes.has(piece):
		var path: String = KIT_DIR + piece + ".glb"
		scenes[piece] = load(path) as PackedScene if ResourceLoader.exists(path) else null
		if scenes[piece] == null:
			push_warning("[VoxelGenHall] missing kit piece: %s" % path)
	var packed: PackedScene = scenes[piece]
	if packed == null:
		return null
	return packed.instantiate() as Node3D


static func _spawn(scenes: Dictionary, parent: Node3D, piece: String, pos: Vector3,
		rot_y: float = 0.0) -> Node3D:
	var at := Transform3D(Basis(Vector3.UP, rot_y), pos)
	var node: Node3D = instance(scenes, StonePattern.piece_at(piece, at))
	if node == null:
		return null
	node.transform = at
	VoxelFlame.light_piece(piece, node)
	parent.add_child(node)
	return node


static func _torch(scenes: Dictionary, parent: Node3D, wall_point: Vector3, rot_y: float, shadows: bool) -> void:
	var forward := Vector3(sin(rot_y), 0, cos(rot_y))
	_spawn(scenes, parent, "torch", wall_point + forward * 0.11, rot_y)
	var light := FireLight.new()
	light.position = wall_point + forward * 0.2 + Vector3(0, 0.5, 0)
	light.light_color = Color(1.0, 0.62, 0.32)
	light.strength = 1.1
	light.omni_range = 7.0
	light.shadow_enabled = shadows
	parent.add_child(light)


static func _steps(half: float) -> Array[float]:
	var out: Array[float] = []
	var t: float = -half + 1.0
	while t < half:
		out.append(t)
		t += 2.0
	return out
