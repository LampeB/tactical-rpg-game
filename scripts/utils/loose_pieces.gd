class_name LoosePieces
extends Node
## Swings what hangs from a character: hair, crest, cape, skirt. They are the `loose_*` nodes
## of a VoxelGen model (voxelgen/moving.py): each has a cage of points, columns that hang from
## a part of the body. The points fall, drag and are pulled back to their rest place here;
## the shader (loose_piece.gdshaderinc) bends the voxels with them and keeps them out of the
## body. A model gets one LoosePieces, whatever the number of its pieces.

## Steps per second of the swing; it is drawn in between.
const RATE := 30.0
const MAX_STEPS := 3
## A piece further than this from the camera, or out of its sight, keeps its last shape.
const REACH := 16.0
## A body that moved more than this in one frame was put elsewhere: its pieces start again.
const JUMP := 1.0

const GRAVITY := 9.8
## Share of the speed kept at each step.
const CLOTH_DRAG := 0.97
const LOCK_DRAG := 0.912
## A lock keeps its shape: it only feels a part of what gravity changes when the head tilts.
const LOCK_WEIGHT := 0.6
## Limits of a point, in lengths of what holds it: how high it rises, how far it goes.
const LOCK_RISE := 0.22
const LOCK_SWING := 0.7
const CAPE_RISE := 0.3
const CAPE_SWING := 0.65
const SKIRT_RISE := 0.6
const SKIRT_SWING := 1.0
## A cape stays spread: the share of the way back to its width at each step.
const CAPE_SPREAD := 0.12
const CLOTH_TURNS := 3
const LOCK_TURNS := 2
## Distance kept from the bones of the legs: thigh, shin.
const THIGH := 0.098
const SHIN := 0.085
## A bent leg holds the cloth further: the knee, and what the top of a boot adds to the shin.
const KNEE := 0.115
const BOOT := 0.035
const CAPE_THIGH := 0.135
const CAPE_SLACK := 0.05
## How far a cape is held off the body, at most: an armour goes in between.
const CAPE_SKIN := 0.05

const MAX_POINTS := 96   ## As in the shader.
const MAX_WALLS := 10

const _LEGS: Array[Array] = [["upper_leg_l", "lower_leg_l", "foot_l"], ["upper_leg_r", "lower_leg_r", "foot_r"]]

## The wind on every character, in metres per second squared; a place sets it and takes it away.
static var wind := Vector3.ZERO

static var _fields: Dictionary = {}  ## body field data -> ImageTexture3D

var _pieces: Array[Piece] = []


class Piece:
	var mesh: MeshInstance3D
	var columns: int
	var rows: int
	var cloth: bool
	var wrap: bool
	var behind: bool
	var stiffness: float
	var side: float
	var rest: PackedVector3Array
	var ties := PackedFloat32Array()  ## length to the point above
	var gaps := PackedFloat32Array()  ## length to the same point of the next column
	var reach := PackedFloat32Array()  ## length to the top of the column
	var at: PackedVector3Array  ## world, unscaled
	var before: PackedVector3Array  ## one step ago: the speed
	var shown: PackedVector3Array  ## offsets at the last step and the one before
	var last: PackedVector3Array
	var walls: Array[Node3D] = []
	var legs: Array[Array] = []
	var owed: float = 0.0
	var place := Vector3.INF
	var size: float = 0.0


## Makes the loose pieces of a VoxelGen model swing; does nothing on a model without any.
static func add_to(model: Node3D) -> LoosePieces:
	var loose: Array[Node] = model.find_children("loose_*", "MeshInstance3D", true, false)
	if loose.is_empty() or model.has_node("LoosePieces"):
		return null
	var pieces := LoosePieces.new()
	pieces.name = "LoosePieces"
	# after the animations of the frame
	pieces.process_priority = 100
	var field: Dictionary = _find_field(model)
	for i in range(loose.size()):
		var mesh: MeshInstance3D = loose[i]
		var extras: Dictionary = mesh.get_meta(&"extras", {})
		if extras.has("cage"):
			pieces._pieces.append(_make_piece(model, mesh, extras["cage"], field))
	model.add_child(pieces)
	return pieces


## Shows or hides a piece ("loose_skirt"): armour takes its place.
static func set_shown(model: Node3D, piece: String, shown: bool) -> void:
	var mesh: Node3D = model.find_child(piece, true, false) as Node3D
	if mesh:
		mesh.visible = shown


static func _find_field(model: Node3D) -> Dictionary:
	var nodes: Array[Node] = model.find_children("*", "Node3D", true, false)
	nodes.push_front(model)
	for i in range(nodes.size()):
		var extras: Dictionary = nodes[i].get_meta(&"extras", {})
		if extras.has("body_field"):
			return extras["body_field"]
	return {}


static func _find_part(model: Node3D, part: String) -> Node3D:
	var found: Node = model.find_child(VoxelGenModel.PART_NAMES.get(part, part), true, false)
	return (found if found else model.find_child(part, true, false)) as Node3D


static func _make_piece(model: Node3D, mesh: MeshInstance3D, cage: Dictionary, field: Dictionary) -> Piece:
	var piece := Piece.new()
	piece.mesh = mesh
	piece.columns = int(cage["columns"])
	piece.rows = int(cage["rows"])
	piece.cloth = cage["cloth"]
	piece.wrap = cage["wrap"]
	piece.behind = cage["behind"]
	piece.stiffness = cage["stiffness"]
	piece.side = cage["side"]
	var flat: Array = cage["rest"]
	for i in range(0, flat.size(), 3):
		piece.rest.append(Vector3(flat[i], flat[i + 1], flat[i + 2]))
	assert(piece.rest.size() <= MAX_POINTS, "[LoosePieces] %s has too many points" % mesh.name)
	for i in range(piece.rest.size()):
		var top: bool = i % piece.rows == 0
		piece.ties.append(0.0 if top else piece.rest[i].distance_to(piece.rest[i - 1]))
		piece.reach.append(0.0 if top else piece.reach[i - 1] + piece.ties[i])
		piece.gaps.append(piece.rest[i].distance_to(piece.rest[mini(i + piece.rows, piece.rest.size() - 1)]))
	if piece.cloth:
		for leg in _LEGS:
			var bones: Array = [_find_part(model, leg[0]), _find_part(model, leg[1]), _find_part(model, leg[2])]
			if not bones.has(null):
				piece.legs.append(bones)
	piece.shown.resize(piece.rest.size())
	piece.last = piece.shown.duplicate()
	var material: ShaderMaterial = VoxelSurfaces.make_loose_material()
	material.set_shader_parameter("columns", piece.columns)
	material.set_shader_parameter("rows", piece.rows)
	material.set_shader_parameter("cloth", piece.cloth)
	if piece.behind:
		material.set_shader_parameter("skin", CAPE_SKIN)
	material.set_shader_parameter("cage_rest", _padded(piece.rest))
	material.set_shader_parameter("cage", _padded(piece.shown))
	_set_walls(model, piece, material, cage["walls"], field)
	mesh.set_surface_override_material(0, material)
	mesh.extra_cull_margin = 0.5
	return piece


## The parts of the body the piece may not enter.
static func _set_walls(model: Node3D, piece: Piece, material: ShaderMaterial, names: Array, field: Dictionary) -> void:
	if field.is_empty():
		return
	var home: Vector3 = _model_place(piece.mesh, model).origin
	var rests := PackedVector3Array()
	var lows := PackedVector3Array()
	var boxes := PackedVector4Array()
	for wall_name in names:
		var part: Node3D = _find_part(model, str(wall_name))
		if part == null or piece.walls.size() == MAX_WALLS:
			push_warning("[LoosePieces] %s: no wall for %s" % [piece.mesh.name, wall_name])
			continue
		var entry: Dictionary = field["parts"][wall_name]
		piece.walls.append(part)
		rests.append(home - _to_vector(entry["pivot"]))
		lows.append(_to_vector(entry["low"]))
		var cells: Vector3 = _to_vector(entry["cells"])
		boxes.append(Vector4(cells.x, cells.y, cells.z, entry["first"]))
	rests.resize(MAX_WALLS)
	lows.resize(MAX_WALLS)
	boxes.resize(MAX_WALLS)
	material.set_shader_parameter("walls", piece.walls.size())
	material.set_shader_parameter("wall_rest", rests)
	material.set_shader_parameter("wall_low", lows)
	material.set_shader_parameter("wall_box", boxes)
	material.set_shader_parameter("body_field", _get_field_texture(field))
	material.set_shader_parameter("field_size", _to_vector(field["size"]))
	material.set_shader_parameter("field_cell", field["cell"])
	material.set_shader_parameter("field_reach", field["reach"])


static func _to_vector(list: Array) -> Vector3:
	return Vector3(list[0], list[1], list[2])


## Place of a node in its model (which may be out of the tree), as the file gives it.
static func _model_place(node: Node3D, model: Node3D) -> Transform3D:
	var at := Transform3D.IDENTITY
	while node != null and node != model:
		at = node.transform * at
		node = node.get_parent() as Node3D
	return at


static func _get_field_texture(field: Dictionary) -> ImageTexture3D:
	var data: String = field["data"]
	if not _fields.has(data):
		var raw: PackedByteArray = Marshalls.base64_to_raw(data).decompress(int(field["bytes"]), FileAccess.COMPRESSION_DEFLATE)
		var size: Vector3i = Vector3i(_to_vector(field["size"]))
		var layers: Array[Image] = []
		for z in range(size.z):
			layers.append(Image.create_from_data(size.x, size.y, false, Image.FORMAT_R8,
				raw.slice(z * size.x * size.y, (z + 1) * size.x * size.y)))
		var texture := ImageTexture3D.new()
		texture.create(Image.FORMAT_R8, size.x, size.y, size.z, false, layers)
		_fields[data] = texture
	return _fields[data]


static func _padded(points: PackedVector3Array) -> PackedVector3Array:
	var out: PackedVector3Array = points.duplicate()
	out.resize(MAX_POINTS)
	return out


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	for piece in _pieces:
		if _is_seen(piece, camera):
			advance(piece, delta)


func _is_seen(piece: Piece, camera: Camera3D) -> bool:
	if not piece.mesh.is_visible_in_tree():
		return false
	if camera == null:
		return true
	var at: Vector3 = piece.mesh.global_position
	return camera.global_position.distance_to(at) < REACH \
		and (camera.is_position_in_frustum(at) or camera.global_position.distance_to(at) < 3.0)


## Swings one piece for `delta` seconds.
func advance(piece: Piece, delta: float) -> void:
	var home: Transform3D = piece.mesh.global_transform
	var size: float = home.basis.get_scale().x
	if size < 0.001:
		return
	# the swing is computed at the size of the model, whatever its scale
	home = Transform3D(home.basis.orthonormalized(), home.origin / size)
	# a model that grows or shrinks starts again too: its place slides with its size
	if piece.at.is_empty() or not is_equal_approx(size, piece.size) \
			or piece.place.distance_to(home.origin) > JUMP / size:
		piece.at = home * piece.rest
		piece.before = piece.at.duplicate()
		piece.shown.fill(Vector3.ZERO)
		piece.last = piece.shown.duplicate()
	piece.place = home.origin
	piece.size = size
	piece.owed = minf(piece.owed + delta, MAX_STEPS / RATE)
	while piece.owed >= 1.0 / RATE:
		piece.owed -= 1.0 / RATE
		_step(piece, home)
	var blend: float = piece.owed * RATE
	var cage := PackedVector3Array()
	cage.resize(MAX_POINTS)
	for i in range(piece.rest.size()):
		cage[i] = piece.last[i].lerp(piece.shown[i], blend)
	var material: ShaderMaterial = piece.mesh.get_surface_override_material(0)
	material.set_shader_parameter("cage", cage)
	if not piece.walls.is_empty():
		var from: Array[Projection] = []
		for i in range(MAX_WALLS):
			from.append(from[0] if i >= piece.walls.size() \
				else Projection(piece.walls[i].global_transform.affine_inverse() * piece.mesh.global_transform))
		material.set_shader_parameter("wall_from", from)


## One step, in the space of the part that carries the piece.
func _step(piece: Piece, home: Transform3D) -> void:
	var back: Transform3D = home.affine_inverse()
	var p: PackedVector3Array = back * piece.at
	var q: PackedVector3Array = back * piece.before
	var rest: PackedVector3Array = piece.rest
	var rows: int = piece.rows
	var count: int = p.size() - rows if piece.wrap else p.size()
	var cloth: bool = piece.cloth
	var pull: Vector3 = back.basis * (Vector3.DOWN * GRAVITY)
	if not cloth:
		pull = (pull - Vector3.DOWN * GRAVITY) * LOCK_WEIGHT
	pull /= RATE * RATE
	var blow: Vector3 = back.basis * _get_gust(home.origin) / (RATE * RATE)
	var drag: float = CLOTH_DRAG if cloth else LOCK_DRAG
	for i in range(count):
		var down: int = i % rows
		if down == 0:
			p[i] = rest[i]
			q[i] = rest[i]
			continue
		var fall: float = float(down) / (rows - 1)
		var now: Vector3 = p[i]
		var next: Vector3 = now + (now - q[i]) * drag + pull + blow * (1.0 if cloth else fall)
		# the stiffness is given for 60 steps per second
		var hold: float = piece.stiffness * (1.0 if cloth else 1.8 - 1.3 * fall)
		q[i] = now
		p[i] = next.lerp(rest[i], 1.0 - (1.0 - hold) * (1.0 - hold))
		if piece.behind:
			p[i].x = lerpf(p[i].x, rest[i].x, CAPE_SPREAD)
	_hold_lengths(piece, p, back, count)
	if piece.behind:
		_limit(piece, p, CAPE_RISE, CAPE_SWING)
	elif not cloth:
		_limit(piece, p, LOCK_RISE, LOCK_SWING)
	if piece.wrap:
		for i in range(rows):
			p[count + i] = p[i]
			q[count + i] = q[i]
	piece.last = piece.shown
	piece.shown = PackedVector3Array()
	piece.shown.resize(p.size())
	for i in range(p.size()):
		piece.shown[i] = p[i] - rest[i]
	piece.at = home * p
	piece.before = home * q


## Brings the points back to their distance from each other, and cloth to its side of the legs.
func _hold_lengths(piece: Piece, p: PackedVector3Array, back: Transform3D, count: int) -> void:
	var rows: int = piece.rows
	var cloth: bool = piece.cloth
	var bones: Array[PackedVector3Array] = []
	for leg in piece.legs:
		var line := PackedVector3Array()
		for k in range(leg.size()):
			var bone: Node3D = leg[k]
			line.append(back * (bone.global_position / piece.mesh.global_basis.get_scale().x))
		bones.append(line)
	for turn in range(CLOTH_TURNS if cloth else LOCK_TURNS):
		if cloth:
			_leave_legs(piece, p, bones, count)
		for i in range(count):
			if i % rows == 0:
				continue
			var line: Vector3 = p[i] - p[i - 1]
			var length: float = line.length()
			if length > 0.000001:
				line *= (length - piece.ties[i]) / length
				if i % rows == 1:
					p[i] -= line
				else:
					p[i - 1] += line * 0.5
					p[i] -= line * 0.5
			var beside: int = i + rows
			if piece.side > 0.0 and (piece.wrap or beside < count):
				beside %= count
				line = p[beside] - p[i]
				length = line.length()
				if length > 0.000001:
					line *= (length - piece.gaps[i]) / length * 0.5 * piece.side
					p[i] += line
					p[beside] -= line
	if piece.wrap:
		_limit(piece, p, SKIRT_RISE, SKIRT_SWING)
	if cloth:
		_leave_legs(piece, p, bones, count)


## A piece swings, it does not fold up onto itself.
static func _limit(piece: Piece, p: PackedVector3Array, rise: float, swing: float) -> void:
	for i in range(p.size()):
		var off: Vector3 = p[i] - piece.rest[i]
		var reach: float = piece.reach[i]
		off.y = minf(off.y, rise * reach)
		p[i] = piece.rest[i] + off.limit_length(swing * reach)


## Cloth stays on its side of the legs: around them for a skirt, behind them for a cape.
static func _leave_legs(piece: Piece, p: PackedVector3Array, bones: Array[PackedVector3Array], count: int) -> void:
	for i in range(count):
		if i % piece.rows == 0:
			continue
		var at: Vector3 = p[i]
		var rest: Vector3 = piece.rest[i]
		if piece.behind:
			at.z = minf(at.z, rest.z + CAPE_SLACK)
		var far: float = Vector2(rest.x, rest.z).length()
		var way := Vector3(rest.x / far, 0.0, rest.z / far)
		var need: float = 0.4 * far
		for line in bones:
			var thigh: bool = at.y > line[1].y
			var from: Vector3 = line[0] if thigh else line[1]
			var to: Vector3 = line[1] if thigh else line[2]
			var bone: Vector3 = from.lerp(to, clampf((from.y - at.y) / maxf(from.y - to.y, 0.01), 0.0, 1.0))
			if piece.behind:
				var beside: float = absf(at.x - bone.x)
				if at.y < from.y and beside < CAPE_THIGH:
					at.z = minf(at.z, bone.z - sqrt(CAPE_THIGH * CAPE_THIGH - beside * beside))
			else:
				var bent: float = 1.0 - clampf((line[0].y - line[1].y) / line[0].distance_to(line[1]), 0.0, 1.0)
				need = maxf(need, bone.dot(way) + (THIGH if thigh else SHIN + BOOT * bent))
				# a bent knee pushes the cloth above and below it too
				var above: float = at.y - line[1].y
				if absf(above) < KNEE:
					need = maxf(need, line[1].dot(way) + sqrt(KNEE * KNEE - above * above) * minf(bent * 2.0, 1.0))
		if not piece.behind:
			at += way * maxf(need - at.dot(way), 0.0)
		p[i] = at


## The wind here and now: it comes in puffs that travel.
static func _get_gust(at: Vector3) -> Vector3:
	if wind == Vector3.ZERO:
		return wind
	var t: float = Time.get_ticks_msec() / 1000.0
	return wind * (0.55 + 0.45 * sin(t * 1.7 + sin(t * 0.7) * 2.0 - at.x * 0.4)) \
		+ Vector3(-wind.z, 0.0, wind.x) * 0.6 * sin(t * 6.3 + at.z * 3.0)
