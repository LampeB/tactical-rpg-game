class_name BowShot
extends RefCounted
## What goes with the clip `bow_shot`: the string, the hand that draws it and the arrow, from
## the quiver to its flight. The clip moves the body; call place() after it at each picture.
## Used by the preview tool, and by a fight once it plays the clip.

const SPEED := 22.0  ## Of the arrow, metres per second.
const GRAVITY := 9.8
const FLIGHT := 0.5  ## Seconds until it is out of sight; later it would be under the ground.
const HOOK_BEFORE := 0.15  ## Seconds from the open fingers to the grab.
const HOOK_AFTER := 0.45
const TURN := 0.3  ## Seconds the bow takes to turn to the string hand, before the notch.
const MOUTH := Vector3(0.0, 0.2, 0.0)  ## Of the quiver.
## The way of the arrow once it is out of the quiver, seen from the body, and when the arrow is
## out, on these ways and on the bow: 0 is the grab, 1 the notch.
const AROUND: Array[Vector3] = [Vector3(-0.6, -0.7, -0.1), Vector3(-0.45, -0.7, 0.55)]
const AROUND_AT: Array[float] = [0.0, 0.36, 0.5, 0.68, 1.0]

var string: BowString
var arrow: Node3D
var _model: Node3D
var _events: Dictionary
var _quiver: Node3D
var _bow: Node3D
var _hand: Node3D
var _way := Vector3.BACK
var _left_from: Vector3
var _drawn: bool = false


## Puts the bow in the left hand, the quiver on the hip and an arrow in `world`. Null when the
## clip has not the three events of a shot, or a model is missing.
static func make(model: Node3D, world: Node, clip: Dictionary, bow: String = "bow") -> BowShot:
	var events: Dictionary = clip.get("events", {})
	var hand: Node3D = PoseAnimPlayer.add_hand_attach(model, "Left")
	var held: Node3D = HeroGear.make_weapon(bow)
	if hand == null or held == null or not events.has_all(["grab", "nock", "release"]):
		if held:
			held.free()
		return null
	hand.add_child(held)
	var shot := BowShot.new()
	shot.string = BowString.add_to(held)
	if shot.string == null:
		held.free()
		return null
	shot._model = model
	shot._bow = held
	shot._events = events
	shot._hand = StringHand.add_marker(model)
	shot._quiver = StringHand.add_quiver(model)
	shot.arrow = HeroGear.make_weapon("arrow")
	if shot._hand == null or shot._quiver == null or shot.arrow == null:
		shot.clear()
		return null
	world.add_child(shot.arrow)
	return shot


## Takes the bow, the quiver and the arrow away, and gives the fist back.
func clear() -> void:
	if is_instance_valid(_model):
		StringHand.set_shown(_model, false)
	if is_instance_valid(_bow):
		_bow.free()
	if is_instance_valid(_quiver):
		_quiver.free()
	if is_instance_valid(arrow):
		arrow.free()


## The string, the hand and the arrow at `time` of the clip.
func place(time: float) -> void:
	var grab: float = _events["grab"]
	var nock: float = _events["nock"]
	var release: float = _events["release"]
	StringHand.set_shown(_model, time >= grab - HOOK_BEFORE and time < release + HOOK_AFTER)
	arrow.visible = time >= grab and time < release + FLIGHT
	var at: Vector3 = _hand.global_position
	if time < nock:
		string.rest()  # a clip may have been cut while it was drawn
		string.turn_to(at, smoothstep(nock - TURN, nock, time))
		_way = _get_way_to_bow(at, inverse_lerp(grab, nock, time))
		_drawn = false
	elif time <= release:
		string.pull_to(at)
		_way = (string.get_arrow_rest() - at).normalized()
		_left_from = at
		_drawn = true
	else:
		if not _drawn:  # no picture fell between the notch and the release
			_way = (string.get_arrow_rest() - at).normalized()
			_left_from = at
			_drawn = true
		string.release()
		# it falls on its way, and its point goes down with it
		var flown: float = time - release
		var pace: Vector3 = _way * SPEED + Vector3.DOWN * GRAVITY * flown
		at = _left_from + (_way * SPEED + Vector3.DOWN * GRAVITY * 0.5 * flown) * flown
		arrow.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, pace.normalized())), at)
		return
	arrow.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, _way)), at)


## Through the mouth of the quiver, then around the thigh, then on the bow; `part` from 0 to 1.
func _get_way_to_bow(at: Vector3, part: float) -> Vector3:
	var body: Basis = _model.global_basis.orthonormalized()
	var mouth: Vector3 = _quiver.global_transform * MOUTH - at
	if part <= AROUND_AT[1]:
		return mouth.normalized()
	var ways: Array[Vector3] = [mouth, mouth]
	for way: Vector3 in AROUND:
		ways.append(body * way)
	ways.append(string.get_arrow_rest() - at)
	var i: int = 0
	while i < AROUND_AT.size() - 2 and part > AROUND_AT[i + 1]:
		i += 1
	var before: Vector3 = ways[maxi(i - 1, 0)].normalized()
	var after: Vector3 = ways[mini(i + 2, ways.size() - 1)].normalized()
	var share: float = clampf(inverse_lerp(AROUND_AT[i], AROUND_AT[i + 1], part), 0.0, 1.0)
	return ways[i].normalized().cubic_interpolate(ways[i + 1].normalized(), before, after, share).normalized()
