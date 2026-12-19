extends Node3D
## Voxel model preview — the mirror that lets an agent SEE what it generated.
##
## Loads the .vox named in tools/vox_preview_target.json, displays it under
## deliberately neutral lighting next to a character-sized reference box, and
## offers three fixed camera angles.
##
## Neutral lighting is the point: the game's warm dungeon ambience hides form
## errors, which is exactly what this scene exists to expose.
##
## Angles cycle with move_left / move_right (existing Input Map actions — this
## scene deliberately adds none).

const TARGET_CONFIG := "res://tools/vox_preview_target.json"

## Scale reference. Sukuna is the project's only hand-authored character and
## therefore its de-facto art standard: 3cm voxels, 62 voxels tall, 1.86m
## assembled. A real figure beside the model makes proportions obvious in a way
## no voxel count does.
const REF_MODEL_DIR := "res://assets/voxels/characters/sukuna"

## Fallback box dimensions, used only if the figure fails to load.
const REF_HEIGHT := 1.86
const REF_WIDTH  := 0.5
const REF_DEPTH  := 0.3

## Camera framing: multiplier applied to the model's bounding radius.
const FRAME_MARGIN := 1.9

## Seconds each camera angle is held before advancing to the next.
const ANGLE_HOLD_SEC := 2.0

## name, yaw (deg), pitch (deg)
const ANGLES: Array = [
	["Face", 0.0, -8.0],
	["Trois-quarts", 35.0, -22.0],
	["Dessus", 20.0, -62.0],
]

var _camera: Camera3D = null
var _model: MeshInstance3D = null
var _label: Label = null

var _angle_index: int = 0
var _angle_timer: float = 0.0
var _ref_height: float = REF_HEIGHT
var _pivot: Vector3 = Vector3.ZERO
var _distance: float = 4.0
var _stats_text: String = ""


func _ready() -> void:
	_build_environment()
	_build_lighting()
	_build_camera()
	_build_overlay()
	_build_reference_box()
	_load_target()
	_apply_angle()


# === Scene construction ===

func _build_environment() -> void:
	## Flat mid-grey background. Anything more interesting competes with the
	## model for attention and makes silhouettes harder to judge.
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.22, 0.22, 0.24)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.57, 0.62)
	env.ambient_light_energy = 0.45

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)


func _build_lighting() -> void:
	## Standard three-point rig, neutral temperatures.
	var key := DirectionalLight3D.new()
	key.light_energy = 1.15
	key.light_color = Color(1.0, 0.98, 0.95)
	key.shadow_enabled = true
	key.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
	add_child(key)

	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.45
	fill.light_color = Color(0.88, 0.92, 1.0)
	fill.shadow_enabled = false
	fill.rotation_degrees = Vector3(-18.0, 55.0, 0.0)
	add_child(fill)

	var rim := DirectionalLight3D.new()
	rim.light_energy = 0.70
	rim.light_color = Color(1.0, 1.0, 1.0)
	rim.shadow_enabled = false
	rim.rotation_degrees = Vector3(12.0, 165.0, 0.0)
	add_child(rim)


func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.fov = 45.0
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


func _build_reference_box() -> void:
	## An actual character beside the model. Proportions are impossible to judge
	## from a render alone, and a plain box tells you a height but nothing about
	## whether the architecture feels right next to a person.
	var holder := Node3D.new()
	holder.name = "ReferenceBox"
	add_child(holder)
	holder.position = Vector3(-1.5, 0.0, 0.0)

	var figure: Node3D = CSGCharacterFactory._try_load_multipart_vox(REF_MODEL_DIR)
	if figure != null:
		holder.add_child(figure)
		# Cosmetic workaround, preview only.
		#
		# VoxImporter maps MagicaVoxel (x, y, z) to Godot (x, z, y). Swapping two
		# axes is a reflection, not a rotation, so every imported model comes out
		# mirrored front-to-back. The correct mapping negates the depth:
		# Godot(x, z, -y).
		#
		# Turning the figure round makes it face the camera for scale reference,
		# but it does NOT undo the mirror — it stays flipped left-to-right. Only
		# fixing VoxImporter does that, and that file is shared with the whole
		# game, so it is deliberately not touched from this debug scene.
		figure.rotation_degrees.y = 180.0
		_ref_height = _node_height(figure)
		return

	# Fallback: the old box, so the scene still works if the model moves.
	var box := BoxMesh.new()
	box.size = Vector3(REF_WIDTH, REF_HEIGHT, REF_DEPTH)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.35, 0.35, 1.0)
	mat.roughness = 0.9
	box.material = mat

	var inst := MeshInstance3D.new()
	inst.mesh = box
	inst.position.y = REF_HEIGHT * 0.5
	holder.add_child(inst)
	_ref_height = REF_HEIGHT


func _node_height(root: Node3D) -> float:
	## Tallest point of an assembled model, walking the pivot hierarchy.
	var top: float = 0.0
	var stack: Array = [[root, 0.0]]
	while not stack.is_empty():
		var entry: Array = stack.pop_back()
		var node: Node = entry[0]
		var base_y: float = entry[1]
		if node is Node3D:
			base_y += (node as Node3D).position.y
		if node is MeshInstance3D:
			var m: Mesh = (node as MeshInstance3D).mesh
			if m != null:
				var ab: AABB = m.get_aabb()
				top = maxf(top, base_y + ab.position.y + ab.size.y)
		for i in range(node.get_child_count()):
			stack.append([node.get_child(i), base_y])
	return top


# === Model loading ===

func _load_target() -> void:
	var vox_path: String = ""
	var voxel_size: float = 0.1

	if FileAccess.file_exists(TARGET_CONFIG):
		var file := FileAccess.open(TARGET_CONFIG, FileAccess.READ)
		if file:
			var raw: String = file.get_as_text()
			file.close()
			var parsed: Variant = JSON.parse_string(raw)
			if parsed is Dictionary:
				var cfg: Dictionary = parsed
				vox_path = str(cfg.get("vox_path", ""))
				voxel_size = float(cfg.get("voxel_size", 0.1))

	if vox_path.is_empty():
		_stats_text = "Aucune cible : %s est absent ou invalide." % TARGET_CONFIG
		_refresh_label()
		return

	var mesh: Mesh = _load_any(vox_path, voxel_size)
	if mesh == null:
		_stats_text = "Echec du chargement : %s" % vox_path
		_refresh_label()
		return

	_model = MeshInstance3D.new()
	_model.mesh = mesh
	_model.name = "Model"
	add_child(_model)

	_measure(vox_path, mesh, voxel_size)


func _load_any(path: String, voxel_size: float) -> Mesh:
	## Accepts a .vox (parsed by VoxImporter) or any mesh asset Godot imports
	## (.obj, .glb, .gltf). The second path is what the offline greedy-meshing
	## pipeline produces, so the preview can compare both representations of
	## the same object without changing scenes.
	if path.get_extension().to_lower() == "vox":
		return VoxImporter.load_vox(path, voxel_size)

	var res: Resource = load(path)
	if res is Mesh:
		return res
	if res is PackedScene:
		# Some importers wrap the mesh in a scene — dig out the first MeshInstance3D.
		var scene_root: Node = (res as PackedScene).instantiate()
		var found: Mesh = _first_mesh(scene_root)
		scene_root.queue_free()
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


func _measure(vox_path: String, mesh: Mesh, _voxel_size: float) -> void:
	var aabb: AABB = mesh.get_aabb()
	var size: Vector3 = aabb.size

	# Frame on the model's centre, not its origin — .vox models sit with their
	# base at Y=0, so the two are never the same.
	_pivot = aabb.position + size * 0.5
	_distance = maxf(size.length() * FRAME_MARGIN * 0.5, 1.2)

	var faces: PackedVector3Array = mesh.get_faces()
	var tris: int = faces.size() / 3

	# Park the reference figure just clear of the model's left edge, standing on
	# the ground plane rather than floating at the model's centre.
	var ref_node := get_node_or_null("ReferenceBox")
	if ref_node is Node3D:
		(ref_node as Node3D).position = Vector3(
			aabb.position.x - 0.55,
			aabb.position.y,
			_pivot.z,
		)

	var kind: String = "grille voxel" if vox_path.get_extension().to_lower() == "vox" else "maillage"

	_stats_text = "%s   [%s]\n%.2f x %.2f x %.2f m  |  %d TRIANGLES\nReference : Sukuna, %.2f m" % [
		vox_path.get_file(),
		kind,
		size.x, size.y, size.z,
		tris,
		_ref_height,
	]


# === Camera angles ===

func _process(delta: float) -> void:
	## Angles advance on a timer rather than on input.
	##
	## Injected input proved unreliable here: the probe acknowledges the events
	## but neither _unhandled_input nor Input.is_action_just_pressed ever sees
	## them in this scene. Rather than spend play/stop cycles chasing it — they
	## are a scarce resource, the debugger session cap is low — the preview
	## simply cycles on its own. An agent captures a few frames a second apart
	## and gets every angle, with no input dependency at all.
	_angle_timer += delta
	if _angle_timer >= ANGLE_HOLD_SEC:
		_angle_timer = 0.0
		_angle_index = (_angle_index + 1) % ANGLES.size()
		_apply_angle()

	# Manual override still works when a human drives the scene.
	if Input.is_action_just_pressed("move_right"):
		_angle_timer = 0.0
		_angle_index = (_angle_index + 1) % ANGLES.size()
		_apply_angle()
	elif Input.is_action_just_pressed("move_left"):
		_angle_timer = 0.0
		_angle_index = (_angle_index - 1 + ANGLES.size()) % ANGLES.size()
		_apply_angle()


func _apply_angle() -> void:
	if _camera == null:
		return
	var entry: Array = ANGLES[_angle_index]
	var yaw: float = float(entry[1])
	var pitch: float = float(entry[2])

	var basis := Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0.0))
	var offset: Vector3 = basis * Vector3(0.0, 0.0, _distance)
	_camera.position = _pivot + offset
	_camera.look_at(_pivot, Vector3.UP)

	_refresh_label()


func _refresh_label() -> void:
	if _label == null:
		return
	var angle_name: String = "?"
	if _angle_index < ANGLES.size():
		var entry: Array = ANGLES[_angle_index]
		angle_name = str(entry[0])
	_label.text = "%s\n\nAngle : %s  (%d/%d)  —  fleches gauche/droite" % [
		_stats_text, angle_name, _angle_index + 1, ANGLES.size(),
	]
