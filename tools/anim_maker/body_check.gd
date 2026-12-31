extends RefCounted
## The collisions of a body with itself: an arm, the string of the bow or the arrow in the
## head, the neck, the trunk or a thigh. The parts are rounded boxes around their voxels; the
## arms, the string and the arrow are lines with a thickness. clip_maker.gd pushes the limbs
## out with it, and reports what is left.

const SOLID: Array[String] = ["Head", "Neck", "Chest", "Hip", "LeftThigh", "RightThigh", "LeftLeg", "RightLeg"]
const ROUND := 0.05  ## Of the corners of the boxes, metres.
const POINTS := 9  ## Along a line.
const ARROW := 0.7
const THICK: Dictionary = {"Arm": 0.04, "Forearm": 0.04, "Hand": 0.05, "string": 0.004, "arrow": 0.008}


class Contact:
	var line: String  ## "RightForearm", "string", "arrow".
	var part: String  ## What it is in.
	var depth: float
	var out: Vector3  ## The way out, in the world.
	var along: float  ## Where on the line, from 0 to 1.


var _boxes: Dictionary = {}  ## part -> [Node3D, AABB]
var _model: Node3D


func _init(model: Node3D) -> void:
	_model = model
	for part in SOLID:
		var node: MeshInstance3D = model.find_child(part, true, false) as MeshInstance3D
		if node:
			_boxes[part] = [node, node.get_aabb()]


## The deepest contact of each line with each part. `string` is null without a bow;
## The bow is in the left hand. `arrow` is its two ends, empty without one.
func find(string: BowString, arrow: PackedVector3Array = []) -> Array[Contact]:
	var found: Array[Contact] = []
	for side: String in ["Left", "Right"]:
		var elbow: Vector3 = _at(side + "Forearm")
		var wrist: Vector3 = _at(side + "Hand")
		_add_line(found, side + "Arm", _at(side + "Arm").lerp(elbow, 0.6), elbow)
		_add_line(found, side + "Forearm", elbow, wrist)
		_add_line(found, side + "Hand", wrist, _at(side + "HandAttach"))
	_add_crossing(found, "RightForearm", _at("RightForearm"), _at("RightHand"), "LeftForearm", 0.08)
	if string:
		var notch: Vector3 = string.get_notch()
		var tips: Array[Vector3] = string.get_tips()
		for i in range(2):
			_add_line(found, "string", notch, tips[i])
			_add_crossing(found, "string", notch, tips[i], "LeftArm", 0.045)
			_add_crossing(found, "string", notch, tips[i], "LeftForearm", 0.045)
	if not arrow.is_empty():
		_add_line(found, "arrow", arrow[0], arrow[1])
		_add_crossing(found, "arrow", arrow[0], arrow[1], "LeftForearm", 0.045)
	return found


## The two ends of an arrow, from its notch.
static func get_arrow(notch: Vector3, way: Vector3) -> PackedVector3Array:
	return [notch, notch + way.normalized() * ARROW]


func _at(part: String) -> Vector3:
	return (_model.find_child(part, true, false) as Node3D).global_position


func _add_line(found: Array[Contact], line: String, from: Vector3, to: Vector3) -> void:
	var thick: float = THICK[line.trim_prefix("Left").trim_prefix("Right")]
	for part in SOLID:
		if not _boxes.has(part):
			continue
		var node: Node3D = _boxes[part][0]
		var box: AABB = _boxes[part][1]
		var inside: Transform3D = node.global_transform.affine_inverse()
		var worst: Contact = null
		for i in range(POINTS):
			var along: float = i / float(POINTS - 1)
			var point: Vector3 = inside * from.lerp(to, along) - box.get_center()
			var depth: float = thick - _get_distance(point, box.size * 0.5)
			if depth > 0.0 and (worst == null or depth > worst.depth):
				worst = Contact.new()
				worst.line = line
				worst.part = part
				worst.depth = depth
				worst.along = along
				worst.out = node.global_basis.orthonormalized() * _get_way_out(point, box.size * 0.5)
		if worst:
			found.append(worst)


## A line against a piece of an arm: `limb` runs to the next joint.
func _add_crossing(found: Array[Contact], line: String, from: Vector3, to: Vector3, limb: String, near: float) -> void:
	var next: String = limb.replace("Arm", "Forearm") if limb.ends_with("Arm") else limb.replace("Forearm", "Hand")
	var gap: PackedVector3Array = Geometry3D.get_closest_points_between_segments(from, to, _at(limb), _at(next))
	var depth: float = near - gap[0].distance_to(gap[1])
	if depth <= 0.0:
		return
	var contact := Contact.new()
	contact.line = line
	contact.part = limb
	contact.depth = depth
	contact.out = (gap[0] - gap[1]).normalized()
	contact.along = 0.5
	found.append(contact)


## From a point to a box with round corners, below 0 inside.
static func _get_distance(point: Vector3, half: Vector3) -> float:
	var round_by: float = minf(ROUND, half[half.min_axis_index()])
	var out: Vector3 = point.abs() - half + Vector3.ONE * round_by
	return out.max(Vector3.ZERO).length() + minf(out[out.max_axis_index()], 0.0) - round_by


static func _get_way_out(point: Vector3, half: Vector3) -> Vector3:
	var slope := Vector3.ZERO
	for axis in range(3):
		var step := Vector3.ZERO
		step[axis] = 0.002
		slope[axis] = _get_distance(point + step, half) - _get_distance(point - step, half)
	return slope.normalized()
