class_name PoseAnimPlayer
extends Node
## Plays a keyframed pose animation (JSON in res://data/animations/) on a rigid-part model.
##
## A clip is a list of key poses. Each pose gives, per body part, an Euler rotation in
## degrees [x, y, z] relative to the part's rest pose. A part that a key leaves out is at
## rest in that key. Convention: model faces +Z, Y up.
## Arm and leg angles are measured from the limb hanging STRAIGHT DOWN, whatever the
## model's rest pose (VoxelGen bodies rest in an A-pose, arms ~35 degrees out): the player
## corrects for the rest angle, so the same clip works on every body. For a limb:
## x < 0 swings it forward (x = -90: arm straight ahead), x > 0 swings it back;
## z swings it sideways (right side: z < 0 is outward, left side: z > 0 is outward).
## Forearm / lower leg: x < 0 bends the elbow forward, x > 0 bends the knee.
## Models built facing -Z (the CSG ones) are handled by setting `front_is_minus_z`.
##
## File format (see docs/animation_format.md):
## {
##   "name": "attack_slash", "length": 1.2,
##   "events": {"hit": 0.62},
##   "keys": [
##     {"t": 0.0, "pose": {}},
##     {"t": 0.3, "ease": "out", "root": [0, -0.05, -0.1],
##      "pose": {"RightArm": [-150, 0, -20], "RightForearm": [-40, 0, 0]}},
##     ...
##   ]
## }
## "root" moves the whole model (metres, model space: x side, y up, z forward).
## "shape" [wide, high, deep, lean to the left, lean forward] stretches the Body part (the slime):
## 1 is its size at rest, a lean is metres per metre of height.
## "ease" shapes the segment that ends at that key: linear, in, out, inout (default).
## "loop": true makes the clip cycle (its last key should equal its first); a looping
## clip never emits `finished`. "hold": true keeps the last pose at the end (a body on the
## ground) instead of going back to rest. "hip_height": height of the hips the clip was
## made for, `root` is scaled to the hips of the model. play() blends from the current pose over `blend` seconds.

signal event_fired(event_name: String)
signal finished

const ANIM_DIR: String = "res://data/animations/"

## Part names the clips may use (the battle skeleton names).
## Limb chains: [segment, child that gives its axis, parent segment or ""].
const LIMBS: Array = [
	["LeftArm", "LeftForearm", ""], ["LeftForearm", "LeftHand", "LeftArm"], ["LeftHand", "", "LeftForearm"],
	["RightArm", "RightForearm", ""], ["RightForearm", "RightHand", "RightArm"], ["RightHand", "", "RightForearm"],
	["LeftThigh", "LeftLeg", ""], ["LeftLeg", "LeftFoot", "LeftThigh"], ["LeftFoot", "", "LeftLeg"],
	["RightThigh", "RightLeg", ""], ["RightLeg", "RightFoot", "RightThigh"], ["RightFoot", "", "RightLeg"],
]

const PARTS: Array[String] = [
	"Hip", "Chest", "Neck", "Head",
	"LeftArm", "LeftForearm", "LeftHand", "RightArm", "RightForearm", "RightHand",
	"LeftThigh", "LeftLeg", "LeftFoot", "RightThigh", "RightLeg", "RightFoot",
	# the beasts (VoxelGenModel.BEAST_PART_NAMES), a part after the one that carries it
	"Body", "Rump", "Jaw", "Tail", "TailTip",
	"FrontLeftLeg", "FrontLeftShin", "FrontLeftFoot", "FrontRightLeg", "FrontRightShin", "FrontRightFoot",
	"BackLeftLeg", "BackLeftShin", "BackLeftFoot", "BackRightLeg", "BackRightShin", "BackRightFoot",
	"LeftWing", "LeftWingMid", "LeftWingTip", "RightWing", "RightWingMid", "RightWingTip",
	"Abdomen", "Fangs", "LeftLeg1", "LeftShin1", "RightLeg1", "RightShin1", "LeftLeg2", "LeftShin2", "RightLeg2", "RightShin2",
	"LeftLeg3", "LeftShin3", "RightLeg3", "RightShin3", "LeftLeg4", "LeftShin4", "RightLeg4", "RightShin4", "Tip",
]

## Clip of a beast for each humanoid clip name, "%s_" being its rig. A name missing here has no
## version for them (rig_clip returns "").
const BEAST_CLIPS: Dictionary[String, String] = {
	"idle": "%s_idle", "walk": "%s_walk", "run": "%s_run", "stance_melee": "%s_idle", "stance_guard": "%s_idle",
	"attack_slash": "%s_bite", "attack_slash_back": "%s_bite", "attack_heavy": "%s_bite",
	"hurt": "%s_hurt", "death": "%s_death",
}
const BEASTS: Array[String] = [
	VoxelGenModel.RIG_QUADRUPED, VoxelGenModel.RIG_BAT, VoxelGenModel.RIG_SPIDER, VoxelGenModel.RIG_SLIME,
]

## Grip point in the hand (hand pivot is at the wrist) and weapon orientation.
const HAND_GRIP_OFFSET := Vector3(0, -0.07, 0)
const HAND_GRIP_ROTATION := Vector3(90, 0, 0)

var front_is_minus_z: bool = false

var _model: Node3D = null
var _clip: Dictionary = {}
var _keys: Array = []
var _length: float = 0.0
var _time: float = 0.0
var _from: float = 0.0  ## Where the clip was started.
var _playing: bool = false
var _nodes: Dictionary = {}       ## part name -> Node3D
var _rest: Dictionary = {}        ## part name -> Basis
var _corr: Dictionary = {}        ## part name -> Quaternion (straight-down -> rest limb axis)
var _rest_q: Dictionary = {}      ## part name -> Quaternion used when a key omits the part
var _held: Dictionary[String, Basis] = {}  ## parts that rest elsewhere (see rest_forearm)
var _rest_pos: Vector3 = Vector3.ZERO
var _fired: Dictionary = {}
var _loop: bool = false
var _hold: bool = false
var _root_scale: float = 1.0
var _blend: float = 0.0
var _blend_from: Dictionary = {}  ## part name -> Quaternion (local) at play() time
var _blend_root: Vector3 = Vector3.ZERO
var _shape: Array[Vector3] = [Vector3.ONE, Vector3.ZERO]  ## Of the Body now: size, lean.
var _blend_shape: Array[Vector3] = [Vector3.ONE, Vector3.ZERO]

static var _cache: Dictionary = {}


static func load_clip(clip_name: String) -> Dictionary:
	## Loads and caches a clip by name (file name without .json). Empty if missing.
	if _cache.has(clip_name):
		return _cache[clip_name]
	var path: String = clip_name if clip_name.ends_with(".json") else ANIM_DIR + clip_name + ".json"
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_warning("PoseAnimPlayer: bad clip file %s" % path)
		return {}
	var clip: Dictionary = parsed
	var keys: Array = clip.get("keys", [])
	keys.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))
	clip["keys"] = keys
	if not clip.has("length"):
		clip["length"] = float(keys[-1]["t"]) if not keys.is_empty() else 0.0
	_cache[clip_name] = clip
	return clip


static func add_hand_attach(model: Node3D, side: String = "Right") -> Node3D:
	## Adds (or returns) a RightHandAttach marker in a rigid-part model's RightHand
	## (LeftHandAttach with side "Left"),
	## oriented so a weapon modelled blade-up points forward with the arm down, edge down.
	## The marker sits on the hand's "grip" socket (glTF node extras written by VoxelGen
	## for a fist, Body.fist: the centre of the hole the handle goes through), else at
	## the centre of the hand mesh.
	var hand: Node3D = model.find_child(side + "Hand", true, false) as Node3D
	if hand == null:
		return null
	var existing: Node = hand.get_node_or_null(side + "HandAttach")
	if existing is Node3D:
		return existing
	var marker := Marker3D.new()
	marker.name = side + "HandAttach"
	marker.position = HAND_GRIP_OFFSET
	var grip: Variant = get_socket(hand, "grip")
	if grip != null:
		marker.position = _vec((grip as Dictionary).get("pos", null))
	else:
		# no socket: the centre of the hand mesh (close enough for a fist)
		var mesh_node: MeshInstance3D = hand as MeshInstance3D
		if mesh_node == null:
			for c in hand.get_children():
				if c is MeshInstance3D:
					mesh_node = c
					break
		if mesh_node != null:
			var local: Vector3 = mesh_node.get_aabb().get_center()
			marker.position = local if mesh_node == hand else mesh_node.transform * local
	marker.rotation_degrees = HAND_GRIP_ROTATION
	hand.add_child(marker)
	return marker


static func get_socket(node: Node, socket_name: String) -> Variant:
	## A VoxelGen socket from the node's glTF extras ({"sockets": {name: {...}}}), or null.
	if not node.has_meta("extras"):
		return null
	var extras: Variant = node.get_meta("extras")
	if extras is Dictionary:
		var sockets: Variant = (extras as Dictionary).get("sockets", null)
		if sockets is Dictionary and (sockets as Dictionary).has(socket_name):
			return (sockets as Dictionary)[socket_name]
	return null


static func rig_clip(model: Node, clip_name: String) -> String:
	## The clip to play on `model` for a humanoid clip name: the version of its rig for a beast, ""
	## on a creature with no rig clips, else the name itself.
	var rig: String = String(model.get_meta("rig", "")) if model != null else ""
	if rig in BEASTS:
		return String(BEAST_CLIPS.get(clip_name, "")).replace("%s", rig)
	if rig == VoxelGenModel.RIG_CREATURE:
		return ""
	return clip_name


static func has_clip(clip_name: String) -> bool:
	return not load_clip(clip_name).is_empty()


static func clip_length(clip_name: String) -> float:
	return float(load_clip(clip_name).get("length", 0.0))


static func clear_cache() -> void:
	_cache.clear()


func bind(model: Node3D) -> void:
	## Finds the parts and records their rest pose. Call while the model is at rest.
	_model = model
	_nodes.clear()
	_rest.clear()
	_held.clear()
	for part_name in PARTS:
		var node: Node = model.find_child(part_name, true, false)
		if node is Node3D:
			_nodes[part_name] = node
			_rest[part_name] = (node as Node3D).transform.basis
	_rest_pos = model.position
	_compute_corrections()


func _compute_corrections() -> void:
	## For each limb segment, C = rotation taking straight down (-Y) to the segment's rest
	## axis (pivot -> child pivot). Local rotation = C_parent * q * C^-1, and a part a
	## key leaves out keeps its rest pose (q = C_parent^-1 * C).
	_corr.clear()
	_rest_q.clear()
	for limb in LIMBS:
		var seg: String = limb[0]
		var child: String = limb[1]
		var par: String = limb[2]
		var c := Quaternion.IDENTITY
		if not child.is_empty() and _nodes.has(child):
			var axis: Vector3 = (_nodes[child] as Node3D).transform.origin.normalized()
			if axis.length() > 0.5 and axis.angle_to(Vector3.DOWN) > deg_to_rad(3.0):
				c = Quaternion(Vector3.DOWN, axis)
		elif _corr.has(par):
			c = _corr[par]
		_corr[seg] = c
	for limb in LIMBS:
		var seg2: String = limb[0]
		var par2: String = limb[2]
		var cp: Quaternion = _corr.get(par2, Quaternion.IDENTITY)
		_rest_q[seg2] = cp.inverse() * (_corr[seg2] as Quaternion)


func rest_forearm(part_name: String, bend: float) -> void:
	## A forearm that carries something rests bent, by `bend` radians: clips go back to that.
	## Call after bind.
	if bend == 0.0 or not _nodes.has(part_name):
		return
	var parent: String = part_name.replace("Forearm", "Arm")
	var rest: Basis = _rest[part_name]
	_held[part_name] = Basis(Vector3.RIGHT, bend)
	_rest_q[part_name] = (_corr[parent] as Quaternion).inverse() \
			* (rest.inverse() * _held[part_name]).get_rotation_quaternion() * (_corr[part_name] as Quaternion)


func play(clip_name: String, blend: float = 0.0, from: float = 0.0) -> bool:
	## Starts a clip at `from` seconds, blending from the current pose until `blend` seconds.
	## Returns false if the clip does not exist.
	var clip: Dictionary = load_clip(clip_name)
	if clip.is_empty() or _model == null:
		return false
	_blend_from.clear()
	_blend = blend
	if blend > 0.0:
		for part_name in _nodes:
			_blend_from[part_name] = (_nodes[part_name] as Node3D).transform.basis.get_rotation_quaternion()
		_blend_root = _model.position
		_blend_shape = _shape.duplicate()
	_set_clip(clip)
	_time = from
	_from = from
	_fired.clear()
	var face: FaceMotion = FaceMotion.of(_model)
	if face:
		face.follow_clip(clip_name, _length)
	_playing = true
	set_process(true)
	apply_at(from)
	return true


func set_clip_data(clip: Dictionary) -> void:
	## Uses a clip dictionary directly (for tools that edit clips in memory).
	_set_clip(clip)


func stop(reset: bool = true) -> void:
	_playing = false
	set_process(false)
	if reset:
		reset_pose()


func is_playing() -> bool:
	return _playing


func get_length() -> float:
	return _length


## The pose the model is in, to give back with set_pose: the parts, then the whole model.
func get_pose() -> Dictionary:
	var pose: Dictionary = {}
	for part_name: String in _nodes:
		pose[part_name] = (_nodes[part_name] as Node3D).transform.basis
	pose["root"] = _model.position
	pose["shape"] = _shape.duplicate()
	return pose


func set_pose(pose: Dictionary) -> void:
	for part_name: String in _nodes:
		(_nodes[part_name] as Node3D).transform.basis = pose.get(part_name, _rest[part_name])
	_model.position = pose["root"]
	_shape.assign(pose["shape"])


func reset_pose() -> void:
	for part_name in _nodes:
		(_nodes[part_name] as Node3D).transform.basis = _held.get(part_name, _rest[part_name])
	if _model:
		_model.position = _rest_pos
	_shape = [Vector3.ONE, Vector3.ZERO]


func _set_clip(clip: Dictionary) -> void:
	_clip = clip
	_keys = clip.get("keys", [])
	_length = float(clip.get("length", 0.0))
	_loop = bool(clip.get("loop", false))
	_hold = bool(clip.get("hold", false))
	_root_scale = _hip_height() / float(clip["hip_height"]) if clip.has("hip_height") else 1.0


func _hip_height() -> float:
	## Height of the hips at rest, in model space; the parts above them have no turn at rest.
	var height := 0.0
	var node: Node3D = _nodes.get("Hip")
	while node != null and node != _model:
		height += node.position.y
		node = node.get_parent() as Node3D
	return height


func _process(delta: float) -> void:
	if not _playing:
		return
	_time += delta
	var events: Dictionary = _clip.get("events", {})
	for ev in events:
		if not _fired.has(ev) and _time >= float(events[ev]):
			_fired[ev] = true
			event_fired.emit(ev)
	if _loop and _length > 0.0:
		apply_at(fmod(_time, _length))
		return
	if _time >= _length:
		apply_at(_length)
		_playing = false
		set_process(false)
		if not _hold:
			reset_pose()
		finished.emit()
		return
	apply_at(_time)


func apply_at(t: float) -> void:
	## Poses the model at time t (seconds). Deterministic, usable from tools.
	if _keys.is_empty() or _model == null:
		return
	var i: int = 0
	while i < _keys.size() - 1 and float(_keys[i + 1]["t"]) <= t:
		i += 1
	var a: Dictionary = _keys[i]
	var b: Dictionary = _keys[mini(i + 1, _keys.size() - 1)]
	var ta: float = float(a["t"])
	var tb: float = float(b["t"])
	var f: float = 1.0
	if tb > ta:
		f = _ease(clampf((t - ta) / (tb - ta), 0.0, 1.0), String(b.get("ease", "inout")))
	var pose_a: Dictionary = a.get("pose", {})
	var pose_b: Dictionary = b.get("pose", {})
	for part_name in _nodes:
		var rq: Quaternion = _rest_q.get(part_name, Quaternion.IDENTITY)
		var qa: Quaternion = _key_quat(pose_a.get(part_name, null), rq)
		var qb: Quaternion = _key_quat(pose_b.get(part_name, null), rq)
		var q: Quaternion = qa.slerp(qb, f)
		var target: Basis = _rest[part_name] * Basis(_local(part_name, q))
		var bw: float = _blend_weight()
		if bw < 1.0 and _blend_from.has(part_name):
			var qf: Quaternion = _blend_from[part_name]
			target = Basis(qf.slerp(target.get_rotation_quaternion(), bw))
		(_nodes[part_name] as Node3D).transform.basis = target
	var ra: Vector3 = _vec(a.get("root", null))
	var rb: Vector3 = _vec(b.get("root", null))
	var root: Vector3 = ra.lerp(rb, f) * _root_scale
	if front_is_minus_z:
		root = Vector3(-root.x, root.y, -root.z)
	var root_pos: Vector3 = _rest_pos + _model.transform.basis * root
	var bw2: float = _blend_weight()
	if bw2 < 1.0 and not _blend_from.is_empty():
		root_pos = _blend_root.lerp(root_pos, bw2)
	_model.position = root_pos
	_apply_shape(a.get("shape", null), b.get("shape", null), f)


func _apply_shape(from: Variant, to: Variant, share: float) -> void:
	var size: Vector3 = _read_size(from).lerp(_read_size(to), share)
	var lean: Vector3 = _read_lean(from).lerp(_read_lean(to), share)
	var weight: float = _blend_weight()
	if weight < 1.0:
		size = _blend_shape[0].lerp(size, weight)
		lean = _blend_shape[1].lerp(lean, weight)
	_shape = [size, lean]
	if _nodes.has("Body") and not (size.is_equal_approx(Vector3.ONE) and lean.is_zero_approx()):
		var body: Node3D = _nodes["Body"]
		body.transform.basis = body.transform.basis * get_shape(size, lean)


static func _read_size(shape: Variant) -> Vector3:
	return Vector3.ONE if shape == null else _vec(shape)


static func _read_lean(shape: Variant) -> Vector3:
	return Vector3.ZERO if shape == null else Vector3(float(shape[3]), 0.0, float(shape[4]))


## Axes of a body `size` times as wide, high and deep, whose top leans by `lean`.
static func get_shape(size: Vector3, lean: Vector3) -> Basis:
	return Basis(Vector3(size.x, 0, 0), Vector3(lean.x, 1.0, lean.z) * size.y, Vector3(0, 0, size.z))


func _blend_weight() -> float:
	if _blend <= 0.0 or not _playing:
		return 1.0
	var x: float = clampf((_time - _from) / _blend, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


func _local(part_name: String, q: Quaternion) -> Quaternion:
	## Pose rotation (straight-limb frame) -> the part's local rotation.
	if not _corr.has(part_name):
		return q
	var par: String = ""
	for limb in LIMBS:
		if limb[0] == part_name:
			par = limb[2]
	var cp: Quaternion = _corr.get(par, Quaternion.IDENTITY)
	return cp * q * (_corr[part_name] as Quaternion).inverse()


func _key_quat(value: Variant, rest_q: Quaternion = Quaternion.IDENTITY) -> Quaternion:
	if value == null:
		return rest_q
	var e: Vector3 = _vec(value)
	if front_is_minus_z:
		e = Vector3(-e.x, e.y, -e.z)
	return Quaternion.from_euler(Vector3(deg_to_rad(e.x), deg_to_rad(e.y), deg_to_rad(e.z)))


static func _vec(value: Variant) -> Vector3:
	if value is Array and (value as Array).size() >= 3:
		var arr: Array = value
		return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return Vector3.ZERO


static func _ease(x: float, mode: String) -> float:
	match mode:
		"linear":
			return x
		"in":
			return x * x * x
		"out":
			return 1.0 - pow(1.0 - x, 3.0)
		_:
			return x * x * (3.0 - 2.0 * x)
