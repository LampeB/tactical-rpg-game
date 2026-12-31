extends RefCounted
## Makes a pose clip (data/animations/) from a sketch: a few points at a few moments. The body
## is posed from the points (body_poser.gd), and physics fills in between: each point follows its
## goal with a spring of its own weight, the hips go where the body keeps its balance, a foot
## on the ground stays there. See docs/animation_format.md#animation-maker.

const _BodyPoser := preload("res://tools/anim_maker/body_poser.gd")
const RATE := 30.0
const STEPS := 8  ## Of physics per picture.
const LIFT := 0.055  ## How high a foot passes, metres.

## Springs: how fast (per second), how damped, and how it starts (below 0 it first goes the
## other way, as a body gathers itself before a move). Heavy parts are slow.
const SPRINGS: Dictionary = {
	"weight": [2.2, 0.95, 0.0], "crouch": [3.0, 0.8, 0.0],
	"hips_turn": [3.0, 0.85, -0.2], "chest_turn": [3.6, 0.65, -0.3],
	"look": [4.5, 0.9, 0.5],
	"LeftFist": [5.0, 0.62, 0.3], "RightFist": [5.5, 0.65, 0.3], "draw": [6.0, 0.95, 0.4],
	"LeftAim": [4.5, 0.8, 0.3], "RightAim": [4.5, 0.8, 0.3],
	"LeftElbow": [3.5, 0.9, 0.0], "RightElbow": [3.5, 0.9, 0.0],
}
const ELBOWS: Dictionary = {"LeftElbow": Vector3(0.6, -0.6, -0.8), "RightElbow": Vector3(-0.6, -0.6, -0.8)}


class Spring:
	var at: Vector3
	var speed := Vector3.ZERO
	var goal: Vector3
	var k1: float
	var k2: float
	var k3: float
	var lead: float  ## Seconds it is late by: its goal is read that much ahead.

	func _init(values: Array, start: Vector3) -> void:
		var turn: float = TAU * float(values[0])
		k1 = 2.0 * float(values[1]) / turn
		k2 = 1.0 / (turn * turn)
		k3 = float(values[2]) * float(values[1]) / turn
		lead = maxf(k1 - k3, 0.0)
		at = start
		goal = start

	func step(to: Vector3, delta: float) -> void:
		var goal_speed: Vector3 = (to - goal) / delta
		goal = to
		speed += (to + goal_speed * k3 - at - speed * k1) * delta / k2
		at += speed * delta


var _sketch: Dictionary
var _keys: Array
var _tracks: Dictionary = {}  ## channel -> Array of [time, Vector3, ease]
var _steps: Dictionary = {}  ## side -> Array of [from time, to time, from place, to place]; a place is (x, z, turn)
var _poser: _BodyPoser
var _player: PoseAnimPlayer  ## Only for its reading of the angles.
## What is wrong with the clip -> [how much at worst, when].
var report: Dictionary = {}
var _springs: Dictionary = {}


## `model` is the body of the sketch, in the tree, at rest.
func make(sketch: Dictionary, model: Node3D) -> Dictionary:
	_sketch = sketch
	_keys = (sketch["keys"] as Array).duplicate()
	_keys.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))
	PoseAnimPlayer.add_hand_attach(model)
	PoseAnimPlayer.add_hand_attach(model, "Left")
	_player = PoseAnimPlayer.new()
	_player.bind(model)
	_poser = _BodyPoser.new(model)
	_read_tracks()
	var clip: Dictionary = _make(model)
	_player.reset_pose()
	_player.free()
	return clip


# ---------------------------------------------------------------------------
# What the sketch asks
# ---------------------------------------------------------------------------

func _read_tracks() -> void:
	for channel: String in SPRINGS:
		var track: Array = []
		for i in range(_keys.size()):
			var key: Dictionary = _keys[i]
			if key.has(channel):
				track.append([float(key["t"]), _to_vector(channel, key[channel]), str(key.get("ease", "inout"))])
		if track.is_empty():
			track.append([0.0, _to_vector(channel, null), "inout"])
		_tracks[channel] = track
	for side in _BodyPoser.SIDES:
		var moves: Array = []
		var place: Vector3 = _rest_place(side)
		var since: float = 0.0
		for i in range(_keys.size()):
			var key: Dictionary = _keys[i]
			if key.has(side + "Foot"):
				var next: Vector3 = _rest_place(side) if key[side + "Foot"] == null else _to_vector("", key[side + "Foot"])
				if not next.is_equal_approx(place):
					moves.append([since, float(key["t"]), place, next])
				place = next
			since = float(key["t"])
		_steps[side] = moves
	# two feet do not leave the ground together: the second one waits for the first
	for i in range(_steps["Left"].size()):
		for j in range(_steps["Right"].size()):
			var left: Array = _steps["Left"][i]
			var right: Array = _steps["Right"][j]
			if left[0] == right[0]:
				var middle: float = lerpf(left[0], left[1], 0.5)
				right[1] = middle
				left[0] = middle


func _rest_place(side: String) -> Vector3:
	var at: Vector3 = _poser.foot_places[side]
	return Vector3(at.x, at.z, 0.0)


static func _to_vector(channel: String, value: Variant) -> Vector3:
	if value is Array:
		return Vector3(value[0], value[1], value[2])
	if value != null:
		return Vector3(float(value), 0.0, 0.0)
	return ELBOWS.get(channel, Vector3.ZERO)


func _read(channel: String, time: float) -> Vector3:
	var track: Array = _tracks[channel]
	var i: int = 0
	while i < track.size() - 1 and float(track[i + 1][0]) <= time:
		i += 1
	if i == track.size() - 1 or time <= float(track[0][0]):
		return track[i][1]
	var part: float = inverse_lerp(track[i][0], track[i + 1][0], time)
	return (track[i][1] as Vector3).lerp(track[i + 1][1], PoseAnimPlayer._ease(part, track[i + 1][2]))


func _get_event(event: String) -> float:
	return float(_sketch["events"][event])


## The sole of a foot: still, or on its way in an arc.
func _get_sole(side: String, time: float) -> Transform3D:
	var place: Vector3 = _rest_place(side)
	var lift: float = 0.0
	var tip: float = 0.0
	for i in range(_steps[side].size()):
		var move: Array = _steps[side][i]
		if time >= float(move[1]):
			place = move[3]
		elif time > float(move[0]):
			var part: float = inverse_lerp(move[0], move[1], time)
			place = (move[2] as Vector3).lerp(move[3], smoothstep(0.08, 0.92, part))
			lift = LIFT * sin(PI * part)
			tip = 0.35 * sin(TAU * part) * (1.0 - part)
	return Transform3D(Basis(Vector3.UP, deg_to_rad(place.z)) * Basis(Vector3.RIGHT, tip), Vector3(place.x, lift, place.y))


func _is_moving(side: String, time: float) -> bool:
	for i in range(_steps[side].size()):
		if time > float(_steps[side][i][0]) and time < float(_steps[side][i][1]):
			return true
	return false


# ---------------------------------------------------------------------------
# What physics makes of it
# ---------------------------------------------------------------------------

func _make(model: Node3D) -> Dictionary:
	for channel: String in SPRINGS:
		_springs[channel] = Spring.new(SPRINGS[channel], _read(channel, 0.0))
	var length: float = _sketch["length"]
	var delta: float = 1.0 / (RATE * STEPS)
	var kicks: Array = (_sketch.get("kicks", []) as Array).duplicate()
	kicks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))
	var hips := Vector3.ZERO
	var frames: Array = []
	for i in range(int(round(length * RATE)) * STEPS + 1):
		var time: float = i * delta
		if i > 0:
			for channel: String in SPRINGS:
				var spring: Spring = _springs[channel]
				var ahead: float = time + spring.lead
				if channel == "draw" and _is_drawing(time):
					ahead = minf(ahead, _get_event(_sketch["string"]["to"]))  # no letting go before the release
				spring.step(_get_goal(channel, ahead), delta)
		if i % STEPS == 0:
			hips = _pose(time, hips)
			_note(time)
			frames.append({"t": snappedf(time, 0.0001), "ease": "linear", "root": _to_list(model.position), "pose": _get_angles()})
		# after the picture: a hand still on the string at that moment would lose its kick
		while not kicks.is_empty() and time >= float(kicks[0]["t"]):
			_kick(kicks.pop_front())
	return {"name": _sketch["name"], "comment": "Made by tools/anim_maker from its sketch: edit the sketch.",
		"length": length, "hip_height": snappedf(_poser.hip_height, 0.001), "events": _sketch["events"], "keys": frames}


## Goal of a point, with what a body does by itself: the weight goes to the foot that stays
## when the other one moves.
func _get_goal(channel: String, time: float) -> Vector3:
	var goal: Vector3 = _read(channel, time)
	if channel == "weight":
		if _is_moving("Left", time):
			goal.x = 0.12
		elif _is_moving("Right", time):
			goal.x = 0.88
	return goal


func _kick(kick: Dictionary) -> void:
	for channel: String in kick:
		if channel != "t" and not _springs.has(channel):
			push_error("[AnimMaker] no point named %s to kick" % channel)
		elif channel != "t":
			_springs[channel].speed += _to_vector("", kick[channel])


func _pose(time: float, hips: Vector3) -> Vector3:
	var pose: Dictionary = {}
	for channel: String in ["hips_turn", "chest_turn", "look", "LeftFist", "RightFist", "LeftElbow", "RightElbow", "LeftAim", "RightAim"]:
		pose[channel] = _springs[channel].at
	for side in _BodyPoser.SIDES:
		pose[side + "Foot"] = _get_sole(side, time)
		var toes: Vector3 = (pose[side + "Foot"] as Transform3D).basis.z
		pose[side + "Knee"] = (toes * Vector3(1, 0, 1)).normalized() + Vector3(0.12 if side == "Left" else -0.12, 0, 0)
	_hold_string(pose, time)
	# breathing, and the shake of an arm that holds the bow drawn
	var strain: float = clampf(_springs["draw"].at.x / 0.5, 0.0, 1.0) if _is_drawing(time) else 0.0
	pose["chest_turn"] += Vector3(0.7 * sin(time * 3.1), 0, 0)
	if strain > 0.0:
		var bow_hand: String = "Left" if _sketch["string"]["hand"] == "Right" else "Right"
		pose[bow_hand + "Fist"] += Vector3(sin(time * 41.0), sin(time * 53.0 + 1.0), 0) * 0.0012 * strain
	# the hips go where the weight of the body falls between the feet as asked
	var over: float = _springs["weight"].at.x
	var spot: Vector3 = _get_middle(pose["RightFoot"]).lerp(_get_middle(pose["LeftFoot"]), over)
	hips.y = -_springs["crouch"].at.x
	for i in range(5):
		pose["hips"] = hips
		_poser.apply(pose)
		var off: Vector3 = spot - _poser.get_mass_centre()
		hips += Vector3(off.x, 0, off.z)
	pose["hips"] = hips
	_poser.apply(pose)
	_poser.keep()
	return hips


## Under the middle of a foot, a little in front of the ankle.
static func _get_middle(sole: Transform3D) -> Vector3:
	var at: Vector3 = sole * Vector3(0, 0, 0.045)
	return Vector3(at.x, 0, at.z)


func _is_drawing(time: float) -> bool:
	if not _sketch.has("string"):
		return false
	return time >= _get_event(_sketch["string"]["from"]) and time <= _get_event(_sketch["string"]["to"]) + 0.001


## Between the notch and the release, the hand is on the string: behind the bow, on the line of
## the arrow. Around those moments it comes to it and leaves it.
func _hold_string(pose: Dictionary, time: float) -> void:
	if not _sketch.has("string"):
		return
	var from: float = _get_event(_sketch["string"]["from"])
	var hand: String = _sketch["string"]["hand"]
	var other: String = "Left" if hand == "Right" else "Right"
	var hold: float = smoothstep(from - 0.22, from, time) if time <= _get_event(_sketch["string"]["to"]) + 0.001 else 0.0
	if hold <= 0.0:
		return
	var aim: Vector3 = (pose[other + "Aim"] as Vector3).normalized()
	var string: Vector3 = pose[other + "Fist"] - aim * (float(_sketch["string"]["brace"]) + _springs["draw"].at.x)
	pose[hand + "Fist"] = (pose[hand + "Fist"] as Vector3).lerp(string, hold)
	pose[hand + "Aim"] = (pose[hand + "Aim"] as Vector3).lerp(aim, hold)
	if hold >= 1.0:
		# the hand leaves the string from where it is
		_springs[hand + "Fist"].at = string
		_springs[hand + "Fist"].speed = Vector3.ZERO
		_springs[hand + "Aim"].at = aim


# ---------------------------------------------------------------------------
# What comes out
# ---------------------------------------------------------------------------

## The angles that PoseAnimPlayer turns back into the pose the body is in.
func _get_angles() -> Dictionary:
	var pose: Dictionary = {}
	for part: String in _player._rest:
		if not _poser.parts.has(part) or part.contains("Attach"):
			continue
		var local := Basis((_player._rest[part] as Basis).inverse() * (_poser.parts[part] as Node3D).transform.basis)
		var turn: Quaternion = local.orthonormalized().get_rotation_quaternion()
		if _player._corr.has(part):
			var parent: String = ""
			for i in range(PoseAnimPlayer.LIMBS.size()):
				if PoseAnimPlayer.LIMBS[i][0] == part:
					parent = PoseAnimPlayer.LIMBS[i][2]
			turn = (_player._corr.get(parent, Quaternion.IDENTITY) as Quaternion).inverse() * turn * (_player._corr[part] as Quaternion)
		pose[part] = _to_list(turn.normalized().get_euler() * (180.0 / PI), 0.01)
	return pose


static func _to_list(value: Vector3, grain: float = 0.0001) -> Array:
	return [snappedf(value.x, grain), snappedf(value.y, grain), snappedf(value.z, grain)]


## The worst of the clip: what a limb misses, and how far the weight is from the feet.
func _note(time: float) -> void:
	for limb: String in _poser.stretched:
		_worst(limb + " too short (mm)", _poser.stretched[limb] * 1000.0, time)
	var centre: Vector3 = _poser.get_mass_centre() * Vector3(1, 0, 1)
	var left: Vector3 = _get_middle(_get_sole("Left", time))
	var right: Vector3 = _get_middle(_get_sole("Right", time))
	if _is_moving("Left", time):
		left = right
	elif _is_moving("Right", time):
		right = left
	var near: Vector3 = Geometry3D.get_closest_point_to_segment(centre, left, right)
	_worst("weight off the feet (mm)", near.distance_to(centre) * 1000.0, time)


func _worst(line: String, value: float, time: float) -> void:
	if not report.has(line) or value > float(report[line][0]):
		report[line] = [value, time]
