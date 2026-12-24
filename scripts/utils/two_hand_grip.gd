class_name TwoHandGrip
extends Node3D
## Keeps the hero's other hand on a two-handed weapon, whatever moves the arms: walk, clips
## of the fights, pose of the camp. The animations know nothing of it: just before each
## picture the arms are bent so that the second fist closes on the weapon's "off_grip"
## socket, and once their place is sent to the picture they get their animated pose back:
## no animation, nor what the player does between two pictures, ever reads ours.

const _REACH := 0.985  ## Part of the arm's length used: a fully straight arm looks stiff.
const _PASSES := 10  ## The wrist depends on the turn of the fist, and the other way round.
const _SLIDE := 1.5  ## The handle does not point straight at the shoulder.
const _ROOM := 0.05  ## Metres between the front of the body and the hands.

var _lead: Array[Node3D] = []  ## Arm, forearm, hand and grip marker holding the weapon.
var _off: Array[Node3D] = []  ## The same for the hand that joins it.
var _weapon: Node3D
var _off_grip: Vector3  ## In the space of the weapon.
## Pose of the animation while ours is on, in angles: read back from a basis, an arm past
## 90 degrees would come back with others, and a tween would go the long way round.
var _animated: Dictionary[Node3D, Vector3] = {}
var _scales: Dictionary[Node3D, Vector3] = {}  ## Turning a part leaves a trace on its scale.
var _chest: AABB  ## Of the body alone, in the space of the Chest part.
var _moved: Array[Node3D] = []  ## The arms and all they carry.


## `side` ("Right" or "Left") holds `weapon`, a node of its hand with the handle along Y; null
## when the model has no arms to bend.
static func create(model: Node3D, side: String, weapon: Node3D, off_grip: Vector3) -> TwoHandGrip:
	var grip := TwoHandGrip.new()
	grip.name = "TwoHandGrip"
	grip._weapon = weapon
	grip._off_grip = off_grip
	grip._lead = _get_arm(model, side)
	grip._off = _get_arm(model, "Left" if side == "Right" else "Right")
	if null in grip._lead or null in grip._off:
		grip.free()
		return null
	for arm: Node3D in [grip._lead[0], grip._off[0]]:
		grip._moved.append(arm)
		grip._moved.append_array(arm.find_children("*", "Node3D", true, false))
	var chest: Node3D = grip._off[0].get_parent()
	grip._chest = (chest as MeshInstance3D).get_aabb() if chest is MeshInstance3D else AABB()
	model.add_child(grip)
	return grip


static func _get_arm(model: Node3D, side: String) -> Array[Node3D]:
	var arm: Array[Node3D] = []
	for part in ["Arm", "Forearm", "Hand", "HandAttach"]:
		arm.append(model.find_child(side + part, true, false) as Node3D)
	return arm


func _enter_tree() -> void:
	RenderingServer.frame_pre_draw.connect(_before_picture)


func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_before_picture)
	release()


## Gives the arms back to the animation.
func release() -> void:
	for part in _animated:
		if is_instance_valid(part):
			part.rotation = _animated[part]
			part.scale = _scales[part]
	_animated.clear()


## Puts both fists on the weapon.
func hold() -> void:
	release()
	for part in _lead.slice(0, 3) + _off.slice(0, 3):
		_animated[part] = part.rotation
		_scales[part] = part.scale
	# The weapon comes closer when the other arm is too short to reach it, and away from
	# the body when the other hand would go through it.
	var hold_at: Vector3 = _weapon.global_transform * _off_grip
	for i in range(_PASSES):
		var wrist: Vector3 = _get_wrist(hold_at)
		var lead_fist: Vector3 = _lead[3].global_position
		var gap: Vector3 = _off[0].global_position - wrist
		var missing: float = maxf(gap.length() - _get_length(_off), 0.0)
		var move: Vector3 = gap.normalized() * missing + _get_way_out(wrist, lead_fist)
		if move.length() < 0.001:
			break
		var lead_turn: Basis = _lead[2].global_basis
		_bend(_lead, _lead[2].global_position + move)
		_lead[2].global_basis = lead_turn
		hold_at = _weapon.global_transform * _off_grip
	# Still too far (a long hilt pulled back in a run): the fist slides along the handle.
	var too_far: float = _off[0].global_position.distance_to(_get_wrist(hold_at)) - _get_length(_off)
	if too_far > 0.001:
		var lead: Vector3 = _lead[3].global_position
		hold_at = hold_at.move_toward(lead, minf(too_far * _SLIDE, hold_at.distance_to(lead) * 0.4))
	for i in range(_PASSES):
		_bend(_off, _get_wrist(hold_at))
		_close_fist()


func _before_picture() -> void:
	if not is_visible_in_tree():
		return
	hold()
	# The scene has already sent its moves of this frame: send these too. Only a rendered
	# capture shows it: without this the tests pass and the arms stay at rest.
	for node in _moved:
		if is_instance_valid(node):
			node.force_update_transform()
	release()


## What brings the other wrist and the leading fist out of the chest and belly, towards the
## front. It fades out next to the body and above it: a weapon swung there does not jump.
func _get_way_out(wrist: Vector3, lead_fist: Vector3) -> Vector3:
	var chest: Node3D = _off[0].get_parent()
	var depth: float = 0.0
	for point: Vector3 in [wrist, lead_fist]:
		var at: Vector3 = chest.to_local(point)
		var beside: float = maxf(absf(at.x) - _chest.end.x, 0.0) + maxf(at.y - _chest.end.y, 0.0)
		depth = maxf(depth, _chest.end.z + _ROOM - 2.0 * beside - at.z)
	return chest.global_basis.z * depth


## Where the wrist must be for the fist, turned as it is, to hold this point.
func _get_wrist(point: Vector3) -> Vector3:
	return point - (_off[3].global_position - _off[2].global_position)


## Turns the hand as little as possible so that the hole of the fist follows the handle.
func _close_fist() -> void:
	var hole: Vector3 = _off[3].global_basis.y.normalized()
	var handle: Vector3 = _weapon.global_basis.y.normalized()
	if hole.dot(handle) < 0.0:
		handle = -handle
	_turn(_off[2], hole, handle)


static func _get_length(arm: Array[Node3D]) -> float:
	return (arm[0].global_position.distance_to(arm[1].global_position)
		+ arm[1].global_position.distance_to(arm[2].global_position)) * _REACH


## Bends shoulder and elbow to put the wrist at `wrist`; the elbow keeps its side.
static func _bend(arm: Array[Node3D], wrist: Vector3) -> void:
	var shoulder: Vector3 = arm[0].global_position
	var upper: float = shoulder.distance_to(arm[1].global_position)
	var lower: float = arm[1].global_position.distance_to(arm[2].global_position)
	var way: Vector3 = wrist - shoulder
	var far: float = clampf(way.length(), absf(upper - lower) + 0.01, (upper + lower) * _REACH)
	var along: Vector3 = way.normalized()
	# The elbow falls down and outwards, clear of the chest.
	var body: Basis = (arm[0].get_parent() as Node3D).global_basis.orthonormalized()
	var outward: float = signf(arm[0].position.x)
	var pole: Vector3 = body * Vector3(outward, -0.9, 0.1)
	pole = (pole - along * pole.dot(along)).normalized()
	var before: float = (upper * upper + far * far - lower * lower) / (2.0 * far)
	var elbow: Vector3 = shoulder + along * before \
		+ pole * sqrt(maxf(upper * upper - before * before, 0.0))
	_turn(arm[0], arm[1].global_position - shoulder, elbow - shoulder)
	_turn(arm[1], arm[2].global_position - arm[1].global_position,
		shoulder + along * far - arm[1].global_position)


static func _turn(part: Node3D, from: Vector3, to: Vector3) -> void:
	part.global_basis = Basis(Quaternion(from.normalized(), to.normalized())) * part.global_basis
