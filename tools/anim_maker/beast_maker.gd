extends RefCounted
## Makes a pose clip (data/animations/) for a beast from a sketch: a gait, waves that come back at
## each turn of the clip, and a few poses at a few moments. Each part follows its goal with a spring
## of its own weight, the legs reach for the places of their feet, and what hangs (tail, ears) is
## dragged by the body. See docs/animation_format.md#beasts.

const RATE := 30.0
const STEPS := 8  ## Of physics per picture.
const TURNS := 3  ## A clip that loops is played so many times before it is written.

## Springs of the poses, as in clip_maker.gd: how fast (per second), how damped.
const SPRINGS: Dictionary = {
	"at": [5.0, 0.8], "shape": [3.6, 0.35], "Body": [4.5, 0.75], "Rump": [4.0, 0.7], "Neck": [5.0, 0.7],
	"Head": [5.5, 0.6], "Jaw": [9.0, 0.7], "Fangs": [8.0, 0.6], "Abdomen": [3.0, 0.5],
}
const SPRING: Array = [5.0, 0.7]
## What hangs: how fast it swings back (per second), how damped, how far its weight is from its
## pivot (metres, in the parent's axes), how much the moves of the body drag it, and the most it
## turns (radians).
const HANGING: Dictionary = {
	"Tail": [1.9, 0.35, Vector3(0, -0.12, -0.2), 0.5, 0.6], "TailTip": [2.2, 0.3, Vector3(0, -0.12, -0.16), 0.55, 0.6],
	"Tip": [2.6, 0.2, Vector3(0, 0.1, 0), 0.35, 0.3], "Abdomen": [2.4, 0.35, Vector3(0, 0.05, -0.3), 0.12, 0.3],
}

## The legs: [upper part, lower part, foot part or "", the way the middle joint points].
const LEGS: Array = [
	["FrontLeft", "FrontLeftLeg", "FrontLeftShin", "FrontLeftFoot", Vector3.FORWARD],
	["FrontRight", "FrontRightLeg", "FrontRightShin", "FrontRightFoot", Vector3.FORWARD],
	["BackLeft", "BackLeftLeg", "BackLeftShin", "BackLeftFoot", Vector3.BACK],
	["BackRight", "BackRightLeg", "BackRightShin", "BackRightFoot", Vector3.BACK],
	["Left1", "LeftLeg1", "LeftShin1", "", Vector3.UP], ["Right1", "RightLeg1", "RightShin1", "", Vector3.UP],
	["Left2", "LeftLeg2", "LeftShin2", "", Vector3.UP], ["Right2", "RightLeg2", "RightShin2", "", Vector3.UP],
	["Left3", "LeftLeg3", "LeftShin3", "", Vector3.UP], ["Right3", "RightLeg3", "RightShin3", "", Vector3.UP],
	["Left4", "LeftLeg4", "LeftShin4", "", Vector3.UP], ["Right4", "RightLeg4", "RightShin4", "", Vector3.UP],
]
const STEP_LIFT := 0.07  ## How high a foot passes when a pose gives it another place, metres.


class Leg:
	var name: String
	var upper: Node3D
	var lower: Node3D
	var foot: Node3D  ## Null: the lower part goes to the ground.
	var bend: Vector3
	var ground: Vector3  ## Where it stands at rest, in the model.
	var end: Vector3  ## End of the lower part, in its axes.


## What is wrong with the clip -> [how much at worst, when].
var report: Dictionary = {}
var _sketch: Dictionary
var _model: Node3D
var _keys: Array
var _length: float
var _loop: bool
var _parts: Dictionary[String, Node3D] = {}
var _legs: Array[Leg] = []
var _springs: Dictionary = {}  ## channel -> [value, speed, goal before]
var _hang: Dictionary = {}  ## part -> [angles, speed, place before, speed of the place]


## `model` is the beast of the sketch, in the tree, at rest, at the origin.
func make(sketch: Dictionary, model: Node3D) -> Dictionary:
	report.clear()
	_sketch = sketch
	_model = model
	_keys = (sketch.get("keys", [{"t": 0.0}]) as Array).duplicate()
	_keys.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))
	_length = float(sketch["length"])
	_loop = bool(sketch.get("loop", false))
	_find_parts()
	var pictures: int = roundi(_length * RATE)
	var delta: float = _length / pictures / STEPS
	var keys: Array = []
	for turn in range(TURNS if _loop else 1):
		keys.clear()
		for i in range(pictures + 1):
			var t: float = i * _length / pictures
			_pose(t)
			keys.append(_read(t))
			if i < pictures:
				for s in range(STEPS):
					_step(t + s * delta, delta)
	if _loop:  # the end is the start, to the last digit
		keys[-1] = (keys[0] as Dictionary).duplicate()
		keys[-1]["t"] = snappedf(_length, 0.0001)
	var clip: Dictionary = {"name": sketch["name"], "comment": "Made by tools/anim_maker from sketches/%s.json." % sketch["name"],
		"length": _length}
	for option: String in ["loop", "hold"]:
		if sketch.has(option):
			clip[option] = sketch[option]
	if not (sketch.get("events", {}) as Dictionary).is_empty():
		clip["events"] = sketch["events"]
	clip["keys"] = keys
	return clip


func _find_parts() -> void:
	for part_name: String in PoseAnimPlayer.PARTS:
		var part: Node3D = _model.find_child(part_name, true, false) as Node3D
		if part:
			_parts[part_name] = part
	for row: Array in LEGS:
		if not _parts.has(row[2]):
			continue
		var leg := Leg.new()
		leg.name = row[0]
		leg.upper = _parts[row[1]]
		leg.lower = _parts[row[2]]
		leg.foot = _parts.get(row[3])
		leg.bend = row[4]
		leg.ground = _get_sole(leg.foot if leg.foot else leg.lower)
		leg.end = leg.foot.position if leg.foot else leg.lower.to_local(leg.ground)
		_legs.append(leg)


## The middle of what touches the ground.
static func _get_sole(part: Node3D) -> Vector3:
	var mesh: Mesh = (part as MeshInstance3D).mesh
	var low: float = part.global_position.y + mesh.get_aabb().position.y + 0.02
	var box := AABB()
	for surface in range(mesh.get_surface_count()):
		for point: Vector3 in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			var at: Vector3 = part.global_transform * point
			if at.y < low:
				box = AABB(at, Vector3.ZERO) if box == AABB() else box.expand(at)
	return Vector3(box.get_center().x, 0.0, box.get_center().z)


## --- Goals ---

## What the poses ask of a channel at `t`; a key that does not give it asks for `rest`.
func _get_goal(channel: String, t: float, rest: Variant) -> Variant:
	var before: Dictionary = _keys[0]
	var after: Dictionary = _keys[-1]
	for key: Dictionary in _keys:
		if float(key["t"]) <= t:
			before = key
		else:
			after = key
			break
	var from: Variant = _read_key(before, channel, rest)
	if float(after["t"]) <= t:
		return from
	var share: float = inverse_lerp(float(before["t"]), float(after["t"]), t)
	return lerp(from, _read_key(after, channel, rest), PoseAnimPlayer._ease(share, String(after.get("ease", "inout"))))


static func _read_key(key: Dictionary, channel: String, rest: Variant) -> Variant:
	var value: Variant = key.get(channel)
	if value == null:
		return rest
	var row: Array = value
	if rest is Vector4:
		return Vector4(row[0], row[1], row[2], row[3] if row.size() > 3 else 0.0)
	return Vector3(row[0], row[1], row[2])


## The waves of a channel: [amplitude of x, y, z, turns per clip, share of a turn it is late by,
## and if need be how sharp: above 0 the wave goes down faster than it comes up].
func _get_wave(channel: String, t: float) -> Vector3:
	var sum := Vector3.ZERO
	for wave: Array in (_sketch.get("waves", {}) as Dictionary).get(channel, []):
		var phase: float = TAU * (t / _length * float(wave[3]) - float(wave[4]))
		if wave.size() > 5:
			phase += float(wave[5]) * sin(phase)
		sum += Vector3(wave[0], wave[1], wave[2]) * sin(phase)
	return sum


func _value(channel: String, t: float, rest := Vector3.ZERO) -> Vector3:
	if not _springs.has(channel):
		var goal: Vector3 = _get_goal(channel, t, rest)
		_springs[channel] = [goal, Vector3.ZERO, goal]
	return (_springs[channel][0] as Vector3) + _get_wave(channel, t)


func _step(t: float, delta: float) -> void:
	for channel: String in _springs:
		var spring: Array = _springs[channel]
		var values: Array = SPRINGS.get(channel, SPRING)
		var turn: float = TAU * float(values[0]) * float(_sketch.get("speed", 1.0))
		var lead: float = 2.0 * float(values[1]) / turn  # read ahead by what the spring is late by
		var ahead: float = t + delta + lead
		ahead = fposmod(ahead, _length) if _loop else ahead
		var goal: Vector3 = _get_goal(channel, ahead, Vector3.ONE if channel == "shape" else Vector3.ZERO)
		spring[1] += ((goal - spring[0]) * turn * turn - spring[1] * 2.0 * float(values[1]) * turn) * delta
		spring[0] += spring[1] * delta
	_drag(t, delta)


## What hangs is late on the body: its weight keeps going when its pivot stops.
func _drag(t: float, delta: float) -> void:
	_pose_body(t)
	for part_name: String in _hang:
		var state: Array = _hang[part_name]
		var values: Array = HANGING[part_name]
		var parent: Node3D = _parts[part_name].get_parent()
		var arm: Vector3 = values[2]
		var place: Vector3 = parent.global_transform * (_parts[part_name].position + arm)
		if state[2] == null:
			state[2] = place
		var speed: Vector3 = (place - state[2]) / delta
		if state[3] == null:
			state[3] = speed
		var pull: Vector3 = parent.global_basis.inverse() * ((state[3] - speed) / delta)
		state[2] = place
		state[3] = speed
		var turn: float = TAU * float(values[0])
		var angles: Vector3 = state[0]
		state[1] += (arm.cross(pull) / arm.length_squared() * float(values[3]) - angles * turn * turn
				- state[1] * 2.0 * float(values[1]) * turn) * delta
		state[0] = (angles + state[1] * delta).limit_length(values[4])


## --- Poses ---

func _pose(t: float) -> void:
	_pose_body(t)
	for leg: Leg in _legs:
		_pose_leg(leg, t)


func _pose_body(t: float) -> void:
	_model.position = _value("at", t)
	for part_name: String in _parts:
		if _is_leg(part_name):
			continue
		var angles: Vector3 = _value(part_name, t)
		var turn := Quaternion.from_euler(angles * (PI / 180.0))
		if HANGING.has(part_name):
			if not _hang.has(part_name):
				_hang[part_name] = [Vector3.ZERO, Vector3.ZERO, null, null]
			var swing: Vector3 = _hang[part_name][0]
			if swing.length() > 0.0001:
				turn = Quaternion(swing.normalized(), swing.length()) * turn
		_parts[part_name].basis = Basis(turn)
	if _has_channel("shape"):
		var shape: Vector3 = _value("shape", t, Vector3.ONE)
		_parts["Body"].basis = _parts["Body"].basis * PoseAnimPlayer.get_shape(shape, _value("lean", t))


func _has_channel(channel: String) -> bool:
	return (_sketch.get("waves", {}) as Dictionary).has(channel) \
			or _keys.any(func(key: Dictionary) -> bool: return key.has(channel))


func _is_leg(part_name: String) -> bool:
	return _legs.any(func(leg: Leg) -> bool:
		return part_name in [str(leg.upper.name), str(leg.lower.name), str(leg.foot.name) if leg.foot else ""])


## Where a foot is: [its place on the ground or above it, how much it is tilted back in degrees].
func _get_foot(leg: Leg, t: float) -> Array:
	var gait: Dictionary = _sketch.get("gait", {})
	if not gait.is_empty():
		return _get_gait_foot(leg, t, gait)
	# a pose gives a place to a foot by its name or by the start of it ("Front", "Left"...), from its
	# rest place; the right ones move a little after the left ones
	var late: float = 0.035 if leg.name.contains("Right") else 0.0
	late += 0.02 * (int(leg.name.right(1)) % 2)
	var at := Vector4.ZERO
	var lift := 0.0
	var before: Vector4 = _get_foot_key(leg, _keys[0])
	at = before
	for i in range(1, _keys.size()):
		var from: float = float(_keys[i - 1]["t"])
		var to: float = float(_keys[i]["t"])
		var place: Vector4 = _get_foot_key(leg, _keys[i])
		var share: float = clampf((t - late - from) / maxf(to - from, 0.001), 0.0, 1.0)
		if share > 0.0:
			at = before.lerp(place, PoseAnimPlayer._ease(share, String(_keys[i].get("ease", "inout"))))
			var on_ground: bool = before.y < 0.01 and place.y < 0.01
			var far: float = Vector2(place.x - before.x, place.z - before.z).length()
			lift = sin(share * PI) * minf(STEP_LIFT, far * 0.5) if on_ground and far > 0.015 else 0.0
		before = place
	return [leg.ground + Vector3(at.x, at.y + lift, at.z), at.w]


static func _get_foot_key(leg: Leg, key: Dictionary) -> Vector4:
	var feet: Dictionary = key.get("feet", {})
	var best := ""
	for group: String in feet:
		if leg.name.begins_with(group) and (best.is_empty() or group.length() > best.length()):
			best = group
	if best.is_empty():
		return Vector4.ZERO if not feet.has("") else _read_key(feet, "", Vector4.ZERO)
	return _read_key(feet, best, Vector4.ZERO)


## `gait`: `steps` per clip, `duty` the share of a step on the ground, `stride` metres covered while
## on it, `lift`, `late` the share of a step each foot is late by, `heel` and `curl` degrees: how the
## foot tilts when it leaves the ground and while it comes back.
func _get_gait_foot(leg: Leg, t: float, gait: Dictionary) -> Array:
	var phase: float = fposmod(t / _length * float(gait.get("steps", 1)) - float(gait["late"].get(leg.name, 0.0)), 1.0)
	var duty: float = gait["duty"]
	var stride: float = gait["stride"]
	var heel: float = gait.get("heel", 0.0)
	var base: Array = (gait.get("base", {}) as Dictionary).get(leg.name.left(4), [0.0, 0.0])
	var ground: Vector3 = leg.ground + Vector3(base[0], 0.0, base[1])
	if phase < duty:
		var on: float = phase / duty
		return [ground + Vector3(0, 0, stride * (0.5 - on)), lerpf(-heel * 0.6, heel, on)]
	var back: float = (phase - duty) / (1.0 - duty)
	var tilt: float = lerpf(heel, -heel * 0.6, smoothstep(0.35, 1.0, back)) + sin(back * PI) * float(gait.get("curl", 0.0))
	# it leaves and lands at the speed of the ground
	var slope: float = -stride / duty * (1.0 - duty)
	var h: float = (-2.0 * back + 3.0) * back * back
	var z: float = -stride * 0.5 + stride * h + slope * (back * (1.0 - back) * (1.0 - back) - back * back * (1.0 - back)) * 0.5
	return [ground + Vector3(0, sin(pow(back, 0.8) * PI) * float(gait["lift"]), z), tilt]


func _pose_leg(leg: Leg, t: float) -> void:
	var foot: Array = _get_foot(leg, t)
	var goal: Vector3 = foot[0]
	var goal_out: Vector3 = leg.ground - _get_rest_place(leg.upper)
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(foot[1]))
	var limp: float = clampf(_value("limp", t).x, 0.0, 1.0)
	var curl: float = _value("curl", t).x
	if limp > 0.0 or curl > 0.0:  # the leg goes with the body, not with the ground
		var carrier: Node3D = leg.upper.get_parent()
		var under: Vector3 = _get_rest_place(leg.upper)
		under = goal.lerp(Vector3(under.x * 1.3, under.y - 0.2, under.z) if leg.foot \
				else Vector3(0.0, under.y - 0.64, under.z * 0.8), curl)
		goal = goal.lerp(carrier.global_transform * (under - _get_rest_place(carrier)), limp)
		goal.y = maxf(goal.y, 0.015)
		tilt = tilt.slerp(carrier.global_basis.orthonormalized() * tilt, limp)
	if leg.foot:  # the ankle, from the sole
		goal += tilt * (-_get_sole_in_foot(leg))
		goal.y = maxf(goal.y, 0.06)
	var parent: Node3D = leg.upper.get_parent()
	var hip: Vector3 = parent.global_transform * leg.upper.position
	var first: float = leg.lower.position.length()
	var second: float = leg.end.length()
	var reach: Vector3 = goal - hip
	var far: float = reach.length()
	var most: float = (first + second) * 0.999
	if far > most:
		_note("%s leg too short (mm)" % leg.name, (far - most) * 1000.0, t)
	far = clampf(far, absf(first - second) * 1.02, most)
	var way: Vector3 = reach.normalized()
	var side: Vector3 = leg.bend
	if leg.bend != Vector3.UP:
		side = parent.global_basis * leg.bend
	elif limp > 0.0:  # a spider curls up with its knees out
		var out := Vector3(goal_out.x, 0.0, goal_out.z).normalized()
		side = side.lerp(parent.global_basis * (Vector3.UP * (0.3 - curl) + out), limp)
	side = (side - way * side.dot(way)).normalized()
	var along: float = (first * first + far * far - second * second) / (2.0 * far)
	var knee: Vector3 = hip + way * along + side * sqrt(maxf(first * first - along * along, 0.0))
	var end: Vector3 = hip + way * far
	var turn: Basis = _aim(knee - hip, side) * _aim(leg.lower.position, leg.bend).inverse()
	leg.upper.global_basis = turn
	leg.lower.global_basis = _aim(end - knee, side) * _aim(leg.end, leg.bend).inverse()
	if leg.foot:
		leg.foot.global_basis = tilt


func _get_sole_in_foot(leg: Leg) -> Vector3:
	if not leg.foot.has_meta("sole"):
		leg.foot.set_meta("sole", leg.ground - _get_rest_place(leg.foot))
	return leg.foot.get_meta("sole")


func _get_rest_place(part: Node3D) -> Vector3:
	var at := Vector3.ZERO
	var node: Node3D = part
	while node != _model:
		at += node.position
		node = node.get_parent()
	return at


## Axes of a bone: y along it, x across the plane it bends in.
static func _aim(way: Vector3, side: Vector3) -> Basis:
	var y: Vector3 = way.normalized()
	var x: Vector3 = side.cross(y).normalized()
	return Basis(x, y, x.cross(y))


func _note(what: String, amount: float, t: float) -> void:
	if amount > float((report.get(what, [0.0]) as Array)[0]):
		report[what] = [amount, t]


## --- Writing ---

func _read(t: float) -> Dictionary:
	var pose: Dictionary = {}
	for part_name: String in _parts:
		var basis: Basis = _parts[part_name].basis
		var angles: Vector3 = basis.orthonormalized().get_euler() * (180.0 / PI)
		if part_name == "Body":
			angles = _value("Body", t)
		if not angles.is_zero_approx():
			pose[part_name] = [snappedf(angles.x, 0.1), snappedf(angles.y, 0.1), snappedf(angles.z, 0.1)]
	var key: Dictionary = {"t": snappedf(t, 0.0001), "ease": "linear", "pose": pose}
	var at: Vector3 = _model.position
	if not at.is_zero_approx():
		key["root"] = [snappedf(at.x, 0.001), snappedf(at.y, 0.001), snappedf(at.z, 0.001)]
	if _has_channel("shape"):
		var shape: Vector3 = _value("shape", t, Vector3.ONE)
		var lean: Vector3 = _value("lean", t)
		key["shape"] = [snappedf(shape.x, 0.001), snappedf(shape.y, 0.001), snappedf(shape.z, 0.001), snappedf(lean.x, 0.001), snappedf(lean.z, 0.001)]
	return key
