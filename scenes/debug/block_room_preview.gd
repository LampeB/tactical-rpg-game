extends Node3D
## Assembles kit blocks into a room so the construction can be inspected.
##
## The point is to see whether blocks actually tile: seams between them,
## how corners read, whether the proportions work at 4 m. Lighting is
## deliberately neutral, as in vox_preview — the game's warm dungeon ambience
## would hide exactly the faults this scene exists to expose.
##
## Rotation is free at placement, so one mesh per wall topology covers all
## four orientations. The wall sets are authored with SOUTH as the base face;
## rotating +90 degrees about Y moves that wall to WEST, 180 to NORTH,
## 270 to EAST.

const KIT_DIR := "res://assets/voxels/kit_mesh"

## Block side in world units. Must match BLOCK_CM in tools/generate_vox_kit.py.
const BLOCK_M := 4.0

## Room footprint in blocks.
const ROOM_W := 5
const ROOM_D := 4

## Which floor/ceiling variant to use. "f" (floor only) for inspection — a
## closed room shows nothing from outside. "fc" is the shipping block.
## exist for vertical stacking and are not exercised here.
const SLABS := "fc"

## Seconds between camera angles.
const ANGLE_HOLD_SEC := 3.0

## Eye height for the interior view. Matches the player capsule in
## dungeon_player.gd (CAP_H 1.8) less a little for the eyes.
const EYE_H := 1.7

## name, yaw (deg), pitch (deg), distance multiplier, interior
##
## The interior view is the one that actually answers whether the room works:
## an orbit from outside shows a tray, not a space you stand in.
const ANGLES: Array = [
	["Interieur, hauteur d'oeil", 0.0, -2.0, 0.0, true],
	["Trois-quarts haut", 35.0, -38.0, 1.0, false],
	["Rasant", 20.0, -8.0, 0.85, false],
	["Dessus", 10.0, -72.0, 1.1, false],
]

var _camera: Camera3D = null
var _label: Label = null
var _angle_index: int = 0
var _angle_timer: float = 0.0
var _pivot: Vector3 = Vector3.ZERO
var _radius: float = 20.0
var _stats: String = ""


func _ready() -> void:
	_build_environment()
	_build_lighting()
	_build_camera()
	_build_overlay()
	_build_room()
	_apply_angle()


func _process(delta: float) -> void:
	_angle_timer += delta
	if _angle_timer >= ANGLE_HOLD_SEC:
		_angle_timer = 0.0
		_angle_index = (_angle_index + 1) % ANGLES.size()
		_apply_angle()


# === Scene construction ===

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.20, 0.20, 0.22)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.57, 0.62)
	env.ambient_light_energy = 0.42

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _build_lighting() -> void:
	var key := DirectionalLight3D.new()
	key.light_energy = 1.1
	key.light_color = Color(1.0, 0.98, 0.95)
	key.shadow_enabled = true
	key.rotation_degrees = Vector3(-50.0, -40.0, 0.0)
	add_child(key)

	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.4
	fill.light_color = Color(0.88, 0.92, 1.0)
	fill.rotation_degrees = Vector3(-15.0, 120.0, 0.0)
	add_child(fill)


func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.fov = 50.0
	add_child(_camera)
	_camera.make_current()


func _build_overlay() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(24, 20)
	_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_label.add_theme_constant_override("outline_size", 6)
	layer.add_child(_label)


# === Room assembly ===

func _build_room() -> void:
	var cache: Dictionary = {}
	var placed: int = 0
	var missing: Array[String] = []
	var tris: int = 0

	for gx in range(ROOM_W):
		for gz in range(ROOM_D):
			var spec: Array = _block_for(gx, gz)
			var key: String = spec[0]
			var yaw: float = spec[1]

			if not cache.has(key):
				cache[key] = _load_block(key)
			var mesh: Mesh = cache[key]
			if mesh == null:
				if not missing.has(key):
					missing.append(key)
				continue

			# Rotate about the cell centre, not the mesh origin.
			#
			# A block's origin sits at its corner, spanning 0..BLOCK_M, so
			# setting rotation on the MeshInstance directly swings the whole
			# block out of its cell — the room came out as a pinwheel of
			# offset walls instead of a closed rectangle. A pivot at the cell
			# centre with the mesh pulled back by half a block fixes it.
			var pivot := Node3D.new()
			pivot.position = Vector3((gx + 0.5) * BLOCK_M, 0.0, (gz + 0.5) * BLOCK_M)
			pivot.rotation_degrees.y = yaw
			add_child(pivot)

			var inst := MeshInstance3D.new()
			inst.mesh = mesh
			inst.position = Vector3(-BLOCK_M * 0.5, 0.0, -BLOCK_M * 0.5)
			pivot.add_child(inst)
			placed += 1
			tris += mesh.get_faces().size() / 3

	_pivot = Vector3((ROOM_W - 1) * BLOCK_M * 0.5, BLOCK_M * 0.4,
					 (ROOM_D - 1) * BLOCK_M * 0.5)
	_radius = maxf(ROOM_W, ROOM_D) * BLOCK_M * 1.5

	_stats = "Salle %d x %d blocs de %.0f m  =  %.0f x %.0f m\n%d blocs poses  |  %d TRIANGLES" % [
		ROOM_W, ROOM_D, BLOCK_M, ROOM_W * BLOCK_M, ROOM_D * BLOCK_M, placed, tris,
	]
	if not missing.is_empty():
		_stats += "\nMANQUANTS : " + ", ".join(missing)


func _block_for(gx: int, gz: int) -> Array:
	## Which topology and rotation this grid cell needs.
	##
	## Wall sets are authored with the wall on SOUTH (low Z). Rotating +90
	## about Y carries it to WEST, 180 to NORTH, 270 to EAST.
	var west: bool = gx == 0
	var east: bool = gx == ROOM_W - 1
	var south: bool = gz == 0
	var north: bool = gz == ROOM_D - 1
	var count: int = int(west) + int(east) + int(south) + int(north)

	if count == 0:
		return ["block_0_%s" % SLABS, 0.0]

	if count == 1:
		if south:
			return ["block_1_%s" % SLABS, 0.0]
		if west:
			return ["block_1_%s" % SLABS, 90.0]
		if north:
			return ["block_1_%s" % SLABS, 180.0]
		return ["block_1_%s" % SLABS, 270.0]

	# Corners. The base set is SOUTH + EAST, so the south-east corner is
	# unrotated and the rest follow the same +90 progression.
	if south and east:
		return ["block_2adj_%s" % SLABS, 0.0]
	if south and west:
		return ["block_2adj_%s" % SLABS, 90.0]
	if north and west:
		return ["block_2adj_%s" % SLABS, 180.0]
	return ["block_2adj_%s" % SLABS, 270.0]


func _load_block(key: String) -> Mesh:
	var path := "%s/%s.obj" % [KIT_DIR, key]
	if not ResourceLoader.exists(path):
		return null
	var res: Resource = load(path)
	if res is Mesh:
		return res
	if res is PackedScene:
		var root: Node = (res as PackedScene).instantiate()
		var found: Mesh = _first_mesh(root)
		root.queue_free()
		return found
	return null


func _first_mesh(node: Node) -> Mesh:
	if node is MeshInstance3D:
		return (node as MeshInstance3D).mesh
	for i in range(node.get_child_count()):
		var found: Mesh = _first_mesh(node.get_child(i))
		if found != null:
			return found
	return null


# === Camera ===

func _apply_angle() -> void:
	if _camera == null:
		return
	var entry: Array = ANGLES[_angle_index]

	if bool(entry[4]):
		# Stand inside, one block in from a corner, looking across the room at
		# eye height — the only view that says whether 4 m of ceiling and a
		# 20 m span actually feel right.
		_camera.position = Vector3(BLOCK_M * 1.2, EYE_H, BLOCK_M * 1.2)
		_camera.look_at(Vector3((ROOM_W - 1) * BLOCK_M,
								EYE_H * 0.9,
								(ROOM_D - 1) * BLOCK_M), Vector3.UP)
	else:
		var basis := Basis.from_euler(Vector3(deg_to_rad(float(entry[2])),
											 deg_to_rad(float(entry[1])), 0.0))
		_camera.position = _pivot + basis * Vector3(0.0, 0.0, _radius * float(entry[3]))
		_camera.look_at(_pivot, Vector3.UP)

	if _label != null:
		_label.text = "%s\n\nAngle : %s  (%d/%d)" % [
			_stats, str(entry[0]), _angle_index + 1, ANGLES.size(),
		]
