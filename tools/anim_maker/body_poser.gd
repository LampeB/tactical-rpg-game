extends RefCounted
## Poses a rigid-part body from a few points: where the hips are, how the trunk turns, where
## the feet and the fists go, what the eyes look at. Knees, elbows and wrists follow.
## Used by the animation maker (clip_maker.gd); the game never needs it.

## Share of the weight of the body in each part, and where it sits between the part and its child.
const MASSES: Dictionary = {
	"Head": [0.08, "", Vector3(0, 0.12, 0)], "Chest": [0.32, "", Vector3(0, 0.17, 0)], "Hip": [0.14, "", Vector3(0, 0.03, 0)],
	"LeftArm": [0.028, "LeftForearm", Vector3.ZERO], "RightArm": [0.028, "RightForearm", Vector3.ZERO],
	"LeftForearm": [0.016, "LeftHand", Vector3.ZERO], "RightForearm": [0.016, "RightHand", Vector3.ZERO],
	"LeftHand": [0.01, "", Vector3(0, -0.08, 0)], "RightHand": [0.01, "", Vector3(0, -0.08, 0)],
	"LeftThigh": [0.1, "LeftLeg", Vector3.ZERO], "RightThigh": [0.1, "RightLeg", Vector3.ZERO],
	"LeftLeg": [0.047, "LeftFoot", Vector3.ZERO], "RightLeg": [0.047, "RightFoot", Vector3.ZERO],
	"LeftFoot": [0.014, "", Vector3(0, -0.04, 0.05)], "RightFoot": [0.014, "", Vector3(0, -0.04, 0.05)],
}
const SIDES: Array[String] = ["Left", "Right"]
## A limb never opens fully: a straight one looks stiff, and snaps.
const STRETCH := 0.992
## The furthest a wrist and a neck may turn from the part before them, in radians.
const WRIST := deg_to_rad(62.0)
const NECK := deg_to_rad(75.0)
## How far a forearm turns its hand around itself, in radians.
const TWIST := deg_to_rad(100.0)
## The furthest an elbow or a knee may go around its limb from a picture to the next, in radians:
## when a fist passes in line with the way of its elbow, that way means nothing for a moment.
const SWIVEL := deg_to_rad(14.0)

var model: Node3D
var parts: Dictionary = {}  ## name -> Node3D
var hip_height: float
var ankle_height: float
var foot_places: Dictionary = {}  ## side -> Vector3 at rest, on the ground
var stretched: Dictionary = {}  ## limb -> how far its goal is out of reach, metres, in the last pose
var _rest: Dictionary = {}  ## name -> Basis
var _down: Dictionary = {}  ## limb part -> rotation from its rest axis to straight down
var _root_rest: Vector3
var _poles: Dictionary = {}  ## limb -> the way its joint pointed in the last picture
var _new_poles: Dictionary = {}
## Side -> how far the hand is turned around its forearm: in the last picture, and in this one.
var _twists: Dictionary = {}
var _new_twists: Dictionary = {}


func _init(body: Node3D) -> void:
	model = body
	for part: String in PoseAnimPlayer.PARTS:
		var node: Node3D = model.find_child(part, true, false) as Node3D
		if node:
			parts[part] = node
			_rest[part] = node.transform.basis
	_root_rest = model.position
	hip_height = _place("Hip").y
	ankle_height = _place("LeftFoot").y
	for side in SIDES:
		foot_places[side] = _place(side + "Foot") * Vector3(1, 0, 1)


## Place of a part in the space the model stands in.
func _place(part: String) -> Vector3:
	return (parts[part] as Node3D).global_position - _root_rest


## `pose` holds "hips" (Vector3, moved from rest), "hips_turn", "chest_turn" (Vector3 of degrees:
## lean forward, turn to the left, tilt; the chest's come on top of the hips'), "look" (Vector3,
## a point), and per side "<Side>Foot" (Transform3D of the sole), "<Side>Fist" (Vector3),
## "<Side>Aim" (Vector3 the knuckles point to, zero to follow the forearm), "<Side>Elbow"
## and "<Side>Knee" (Vector3, the way they point).
func apply(pose: Dictionary) -> void:
	stretched.clear()
	for part: String in parts:
		(parts[part] as Node3D).transform.basis = _rest[part]
	model.position = _root_rest + pose["hips"]
	_part("Hip").basis = _turned(pose["hips_turn"])
	_part("Chest").basis = _turned(pose["chest_turn"])
	for side in SIDES:
		var sole: Transform3D = pose[side + "Foot"]
		var ankle: Vector3 = _root_rest + sole.origin + sole.basis.y * ankle_height
		_reach(side + "Leg", [_part(side + "Thigh"), _part(side + "Leg"), _part(side + "Foot")], ankle, pose[side + "Knee"])
		_part(side + "Foot").global_basis = sole.basis
	for side in SIDES:
		_put_fist(side, _root_rest + pose[side + "Fist"], pose[side + "Aim"], pose[side + "Elbow"])
	_look_at(_root_rest + pose["look"])


## The pose is the one of the picture: the next one starts from there.
func keep() -> void:
	_poles = _new_poles.duplicate()
	_twists = _new_twists.duplicate()


func get_mass_centre() -> Vector3:
	var centre := Vector3.ZERO
	var total: float = 0.0
	for part: String in MASSES:
		var entry: Array = MASSES[part]
		var node: Node3D = _part(part)
		var at: Vector3 = node.global_transform * (entry[2] as Vector3)
		if entry[1] != "":
			at = node.global_position.lerp(_part(entry[1]).global_position, 0.45)
		centre += at * float(entry[0])
		total += float(entry[0])
	return centre / total - _root_rest


func get_fist(side: String) -> Vector3:
	return _part(side + "HandAttach").global_position - _root_rest


## In the world, unlike get_fist.
func get_place(part: String) -> Vector3:
	return _part(part).global_position


func _part(part: String) -> Node3D:
	if not parts.has(part):
		parts[part] = model.find_child(part, true, false)
		_rest[part] = (parts[part] as Node3D).transform.basis
	return parts[part]


static func _turned(degrees: Vector3) -> Basis:
	return Basis.from_euler(degrees * (PI / 180.0))


## The wrist depends on the turn of the hand, and the other way round: a few passes.
func _put_fist(side: String, goal: Vector3, aim: Vector3, elbow: Vector3) -> void:
	var arm: Array[Node3D] = [_part(side + "Arm"), _part(side + "Forearm"), _part(side + "Hand")]
	var grip: Node3D = _part(side + "HandAttach")
	for i in range(6):
		_reach(side + "Arm", arm, goal - (grip.global_position - arm[2].global_position), elbow)
		arm[2].transform.basis = _rest[side + "Hand"]
		if aim != Vector3.ZERO:
			_aim_hand(side, arm, aim)


## Points the hand at a direction, thumb up, as far as the wrist allows; a short `aim` only
## turns it a part of the way.
func _aim_hand(side: String, arm: Array[Node3D], aim: Vector3) -> void:
	var down: Vector3 = -aim.normalized()
	# thumb up; a hand that points up or down has it to the front
	var above: Vector3 = Vector3.UP.lerp(Vector3.BACK, smoothstep(0.6, 0.95, absf(down.y)))
	var up: Vector3 = (above - down * down.dot(above)).normalized()
	var wanted := Basis(down.cross(up), down, up)
	var forearm: Quaternion = arm[1].global_basis.get_rotation_quaternion()
	var turn: Quaternion = forearm.inverse() * wanted.get_rotation_quaternion()
	if turn.get_angle() > PI:
		turn = -turn
	# around itself a hand turns with the forearm, much further than the wrist bends
	var twist := Quaternion(0.0, turn.y, 0.0, turn.w)
	twist = twist.normalized() if twist.length() > 0.01 else Quaternion.IDENTITY
	var bend: Quaternion = turn * twist.inverse()
	# from a picture to the next it goes on the same way round, and stops at its limit
	var angle: float = 2.0 * atan2(twist.y, twist.w)
	if _twists.has(side):
		angle = _twists[side] + angle_difference(_twists[side], angle)
	_new_twists[side] = clampf(angle, -TWIST, TWIST)
	var share: float = minf(aim.length(), 1.0)
	turn = _limit(bend, WRIST, share) * Quaternion(Vector3.UP, _new_twists[side] * share)
	arm[2].global_basis = Basis(forearm * turn)


static func _limit(turn: Quaternion, most: float, share: float) -> Quaternion:
	if turn.w < 0.0:
		turn = -turn
	return Quaternion.IDENTITY.slerp(turn, minf(1.0, most / maxf(turn.get_angle(), 0.001)) * share)


## Bends a limb of two pieces so that its end is at `goal`; the joint points to `way`.
func _reach(limb: String, chain: Array[Node3D], goal: Vector3, way: Vector3) -> void:
	var from: Vector3 = chain[0].global_position
	var upper: float = chain[1].position.length()
	var lower: float = chain[2].position.length()
	var line: Vector3 = goal - from
	var most: float = (upper + lower) * STRETCH
	stretched[limb] = maxf(line.length() - most, 0.0)
	var far: float = clampf(line.length(), absf(upper - lower) + 0.02, most)
	var along: Vector3 = line.normalized()
	var pole: Vector3 = (way - along * way.dot(along)).normalized()
	if _poles.has(limb):
		var last: Vector3 = _poles[limb]
		last = (last - along * last.dot(along)).normalized()
		pole = last.rotated(along, clampf(last.signed_angle_to(pole, along), -SWIVEL, SWIVEL)).normalized()
	_new_poles[limb] = pole
	var before: float = (upper * upper + far * far - lower * lower) / (2.0 * far)
	var joint: Vector3 = from + along * before + pole * sqrt(maxf(upper * upper - before * before, 0.0))
	# both pieces turn around the same hinge, across the plane of the limb
	var hinge: Vector3 = along.cross(pole if limb.ends_with("Leg") else -pole)
	_point(chain[0], chain[1].position, joint - from, hinge)
	_point(chain[1], chain[2].position, from + along * far - joint, hinge)


## Turns a part so that `axis` (its child, in its own space) points along `to`, and so that it
## bends around `hinge`.
static func _point(part: Node3D, axis: Vector3, to: Vector3, hinge: Vector3) -> void:
	var a: Vector3 = axis.normalized()
	var b: Vector3 = to.normalized()
	var front: Vector3 = (Vector3.BACK - a * a.z).normalized()
	part.global_basis = Basis(hinge, b, hinge.cross(b)) * Basis(a.cross(front), a, front).inverse()


func _look_at(point: Vector3) -> void:
	var head: Node3D = _part("Head")
	var way: Vector3 = (point - head.global_position - Vector3(0, 0.12, 0)).normalized()
	var side: Vector3 = Vector3.UP.cross(way).normalized()
	var wanted: Quaternion = Basis(side, way.cross(side), way).get_rotation_quaternion()
	var chest: Quaternion = _part("Chest").global_basis.get_rotation_quaternion()
	var turn: Quaternion = chest.inverse() * wanted
	if turn.get_angle() > PI:
		turn = -turn
	turn = Quaternion.IDENTITY.slerp(turn, minf(1.0, NECK / maxf(turn.get_angle(), 0.001)))
	# the neck takes a third of it
	_part("Neck").transform.basis = Basis(Quaternion.IDENTITY.slerp(turn, 0.35))
	head.transform.basis = Basis(Quaternion.IDENTITY.slerp(turn, 0.35).inverse() * turn)
