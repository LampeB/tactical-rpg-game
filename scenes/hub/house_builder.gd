extends RefCounted
## Assembles a walk-in house from the VoxelGen house kit
## (assets/voxelgen/village/hk_*.glb, VoxelGen library/house_kit.py), the way
## RoomInstance assembles a dungeon room from the dungeon kit.
##
## A house is a footprint of `cells` (2 m cells: x = width along the front,
## y = depth, always DEPTH_CELLS: the kit has 6 m roofs only), `floors`
## storeys of 3 m, windows, a thatched gable roof.
## With `door` it has an open doorway in front (+Z, turned by `yaw`) in cell
## cells.x / 2 (the middle cell, or the one right of the middle on an even
## width) and its ground storey can be entered: plank floor, a few props.
## Without, it is a closed facade. Its walls always collide, and an open
## house's ceiling too, so the follow camera stays in the room. Everything
## above the ground storey (upper storey, ceiling, roof, gables) sits under
## one `upper` node; it stays visible while the party is inside (Thomas,
## 2026-12-23: the roof does not vanish, the camera comes closer instead).
## The node is kept so a later look (cut-away, fade) can act on it.
## See docs/hub-and-missions.md, "3D hub".

const VILLAGE_DIR := "res://assets/voxelgen/village/"
const KIT_DIR := "res://assets/voxelgen/kit/"
const CELL := 2.0
## Every house is 3 cells (6 m) deep: hk_roof_d6 / hk_gable_d6.
const DEPTH_CELLS := 3
const STOREY := 3.0
const THICK := 0.25
## Roof rise per metre of run and eave overhang, as in house_kit.py.
const SLOPE := 0.8
const OVER := 0.5
## Plank floor: 0.2 m thick, top 8 cm above the street.
const FLOOR_TOP := 0.08
## Doorway half width and lintel height (hk_wall_door).
const DOOR_HALF := 0.6
const LINTEL_Y := 2.25
## The pieces that meet a wall's outside face from behind (the ends of the
## crossing walls, the edges of the floors) stop this short of it: on the same
## plane, the two textures would flicker through each other.
const TUCK := 0.01
## Thickness of an open house's ceiling collision, under the upper floor.
const CEILING_T := 0.2
## Collision box of an interior prop.
const PROP_BOX := Vector3(0.8, 1.0, 0.8)
## Wall collision is taller than the ground storey so the follow camera
## stays outside the upper storey too.
const WALL_COLLISION_H := 6.0
## Props of the dungeon kit standing inside, against the back wall.
const INTERIOR_PROPS: Array[String] = ["barrel", "item_table", "bedroll", "chest_v2", "counter"]

static var _meshes: Dictionary = {}


## Builds one house under `parent` and its collision under `body`.
## spec: {pos: Vector3, yaw: float, cells: Vector2i, floors: int, door: bool,
## seed: int}.
## Returns {root: Node3D, upper: Node3D, half: Vector2} (half = footprint
## half-size in house-local x/z, for inside()).
static func build(parent: Node3D, body: StaticBody3D, spec: Dictionary) -> Dictionary:
	var cells: Vector2i = spec["cells"]
	var floors: int = int(spec.get("floors", 1))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(spec.get("seed", 0))
	var root := Node3D.new()
	root.name = "House"
	root.position = spec["pos"]
	root.rotation.y = float(spec["yaw"])
	parent.add_child(root)
	var upper := Node3D.new()
	upper.name = "Upper"
	root.add_child(upper)

	var w: float = cells.x * CELL
	var d: float = cells.y * CELL
	var hw: float = w / 2.0
	var hd: float = d / 2.0
	var has_door: bool = bool(spec.get("door", true))
	# middle cell, or right of the middle on an even width; -1 = no door
	var door_cell: int = (cells.x >> 1) if has_door else -1
	var lower: Dictionary = {}
	var up: Dictionary = {}
	# see TUCK: a whole row is drawn in a little, so its pieces still touch
	var in_x: float = 1.0 - TUCK / hw
	var in_z: float = 1.0 - TUCK / hd

	for f in range(floors):
		var y: float = f * STOREY
		var into: Dictionary = lower if f == 0 else up
		# front (+Z) and back (-Z) walls, one piece per cell
		for i in range(cells.x):
			var x: float = (-hw + CELL * (i + 0.5)) * in_x
			var front: String = _wall_piece(f, i == door_cell and f == 0, (i + f) % 2 == 0)
			_add(into, front, Transform3D(Basis().scaled(Vector3(in_x, 1.0, 1.0)), Vector3(x, y, hd - THICK / 2.0)))
			var back: String = _wall_piece(f, false, rng.randf() < 0.4)
			_add(into, back, Transform3D(Basis(Vector3.UP, PI).scaled(Vector3(in_x, 1.0, 1.0)), Vector3(x, y, -hd + THICK / 2.0)))
		# side walls, outside faces towards +X and -X
		for j in range(cells.y):
			var z: float = (-hd + CELL * (j + 0.5)) * in_z
			var window: bool = (j % 2) == (f % 2)
			_add(into, _wall_piece(f, false, window),
				Transform3D(Basis(Vector3.UP, PI / 2.0).scaled(Vector3(1.0, 1.0, in_z)), Vector3(hw - THICK / 2.0, y, z)))
			_add(into, _wall_piece(f, false, not window),
				Transform3D(Basis(Vector3.UP, -PI / 2.0).scaled(Vector3(1.0, 1.0, in_z)), Vector3(-hw + THICK / 2.0, y, z)))

	# floors: planks on the ground storey, a ceiling (the next floor) above it
	for i in range(cells.x):
		for j in range(cells.y):
			var at := Vector3((-hw + CELL * (i + 0.5)) * in_x, FLOOR_TOP - 0.2, (-hd + CELL * (j + 0.5)) * in_z)
			var tucked := Basis.from_scale(Vector3(in_x, 1.0, in_z))
			_add(lower, "hk_floor", Transform3D(tucked, at))
			_add(up, "hk_floor", Transform3D(tucked, at + Vector3(0.0, STOREY - FLOOR_TOP, 0.0)))

	# roof: one slope piece per cell on each side, gables on the two ends
	var top: float = floors * STOREY
	assert(cells.y == DEPTH_CELLS, "[HouseBuilder] houses are %d cells deep" % DEPTH_CELLS)
	var run: float = hd + OVER
	var roof_y: float = top - SLOPE * OVER
	for i in range(cells.x):
		var x: float = -hw + CELL * (i + 0.5)
		_add(up, "hk_roof_d6", Transform3D(Basis(), Vector3(x, roof_y, run / 2.0)))
		_add(up, "hk_roof_d6",
			Transform3D(Basis(Vector3.UP, PI), Vector3(x, roof_y, -run / 2.0)))
	_add(up, "hk_gable_d6",
		Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(hw - THICK / 2.0, top, 0.0)))
	_add(up, "hk_gable_d6",
		Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(-hw + THICK / 2.0, top, 0.0)))

	_emit(root, lower)
	_emit(upper, up)
	if has_door:
		_add_props(root, body, rng, hw, hd)
	_add_collision(body, root.transform, door_cell, hw, hd)
	return {"root": root, "upper": upper, "half": Vector2(hw, hd), "door": has_door,
		"door_local": Vector3(-hw + CELL * (door_cell + 0.5), 0.0, hd) if has_door else Vector3.ZERO}


## World position of a house's doorway (on its front face), or null-like
## Vector3.INF when it has none.
static func door_position(house: Dictionary) -> Vector3:
	if not house.get("door", false):
		return Vector3.INF
	return (house["root"] as Node3D).global_transform * (house["door_local"] as Vector3)


## True when a world position is inside the house footprint (its walls).
static func inside(house: Dictionary, world_pos: Vector3) -> bool:
	var root: Node3D = house["root"]
	var local: Vector3 = root.global_transform.affine_inverse() * world_pos
	var half: Vector2 = house["half"]
	return absf(local.x) < half.x - THICK and absf(local.z) < half.y - THICK


static func _wall_piece(storey: int, door: bool, window: bool) -> String:
	if door:
		return "hk_wall_door"
	if storey == 0:
		return "hk_wall_window" if window else "hk_wall"
	return "hk_wall_up_window" if window else "hk_wall_up"


static func _add(into: Dictionary, piece: String, xform: Transform3D) -> void:
	if not into.has(piece):
		into[piece] = []
	(into[piece] as Array).append(xform)


## One MultiMesh per piece kind under `parent`.
static func _emit(parent: Node3D, pieces: Dictionary) -> void:
	for piece in pieces:
		var mesh: Mesh = mesh_for(str(piece))
		if mesh == null:
			continue
		var xforms: Array = pieces[piece]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = xforms.size()
		for i in range(xforms.size()):
			mm.set_instance_transform(i, xforms[i])
		var inst := MultiMeshInstance3D.new()
		inst.name = str(piece)
		inst.multimesh = mm
		parent.add_child(inst)


## Two or three props against the back wall, picked by the house seed.
static func _add_props(root: Node3D, body: StaticBody3D, rng: RandomNumberGenerator,
		hw: float, hd: float) -> void:
	var count: int = 2 + rng.randi() % 2
	for k in range(count):
		var name: String = INTERIOR_PROPS[rng.randi() % INTERIOR_PROPS.size()]
		var packed: PackedScene = scene_for(name)
		if packed == null:
			continue
		var node: Node3D = packed.instantiate() as Node3D
		var x: float = lerpf(-hw + 0.9, hw - 0.9, (k + 0.5) / count)
		node.position = Vector3(x, FLOOR_TOP, -hd + 0.8)
		root.add_child(node)
		_box(body, root.transform, node.position + Vector3(0.0, PROP_BOX.y / 2.0, 0.0), PROP_BOX)


## Wall boxes (layer 1) in house space: full pieces, with the doorway left open.
static func _add_collision(body: StaticBody3D, xf: Transform3D, door_cell: int,
		hw: float, hd: float) -> void:
	var h: float = WALL_COLLISION_H
	var w: float = hw * 2.0
	# back and the two sides
	_box(body, xf, Vector3(0.0, h / 2.0, -hd + THICK / 2.0), Vector3(w, h, THICK))
	_box(body, xf, Vector3(hw - THICK / 2.0, h / 2.0, 0.0), Vector3(THICK, h, hd * 2.0))
	_box(body, xf, Vector3(-hw + THICK / 2.0, h / 2.0, 0.0), Vector3(THICK, h, hd * 2.0))
	var fz: float = hd - THICK / 2.0
	if door_cell < 0:
		_box(body, xf, Vector3(0.0, h / 2.0, fz), Vector3(w, h, THICK))
		return
	# front: left of the door, right of the door, above the door
	var door_x: float = -hw + CELL * (door_cell + 0.5)
	var gap: float = DOOR_HALF
	var left_w: float = (door_x - gap) - (-hw)
	var right_w: float = hw - (door_x + gap)
	if left_w > 0.0:
		_box(body, xf, Vector3(-hw + left_w / 2.0, h / 2.0, fz), Vector3(left_w, h, THICK))
	if right_w > 0.0:
		_box(body, xf, Vector3(hw - right_w / 2.0, h / 2.0, fz), Vector3(right_w, h, THICK))
	_box(body, xf, Vector3(door_x, (LINTEL_Y + h) / 2.0, fz), Vector3(gap * 2.0, h - LINTEL_Y, THICK))
	# the ceiling (underside of the upper storey's floor), for the camera ray
	var ceil_y: float = STOREY - FLOOR_TOP - CEILING_T / 2.0
	_box(body, xf, Vector3(0.0, ceil_y, 0.0), Vector3(w - THICK * 2.0, CEILING_T, hd * 2.0 - THICK * 2.0))
	# the floor step
	_box(body, xf, Vector3(0.0, FLOOR_TOP / 2.0, 0.0), Vector3(w - THICK * 2.0, FLOOR_TOP, hd * 2.0 - THICK * 2.0))


static func _box(body: StaticBody3D, xf: Transform3D, local: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.transform = xf * Transform3D(Basis(), local)
	body.add_child(col)


## First mesh of a village (or dungeon kit) glb, cached.
static func mesh_for(asset: String) -> Mesh:
	if _meshes.has(asset):
		return _meshes[asset]
	var mesh: Mesh = null
	var packed: PackedScene = scene_for(asset)
	if packed:
		var node: Node = packed.instantiate()
		var found: Array[Node] = node.find_children("*", "MeshInstance3D", true, false)
		if not found.is_empty():
			mesh = (found[0] as MeshInstance3D).mesh
		node.free()
	_meshes[asset] = mesh
	return mesh


static func scene_for(asset: String) -> PackedScene:
	for dir in [VILLAGE_DIR, KIT_DIR]:
		var path: String = str(dir) + asset + ".glb"
		if ResourceLoader.exists(path):
			return load(path) as PackedScene
	DebugLogger.log_warn("missing village asset: %s" % asset, "Hub")
	return null
