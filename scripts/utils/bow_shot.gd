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
const ASIDE := Vector3(-0.55, -0.7, 0.5)  ## On its way to the bow, the arrow passes beside the leg.

var string: BowString
var arrow: Node3D
var _model: Node3D
var _events: Dictionary
var _quiver: Node3D
var _bow: Node3D
var _hand: Node3D
var _way := Vector3.BACK
var _left_from: Vector3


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
	StringHand.set_shown(_model, false)
	for node: Node3D in [_bow, _quiver, arrow]:
		if is_instance_valid(node):
			node.free()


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
	elif time <= release:
		string.pull_to(at)
		_way = (string.get_arrow_rest() - at).normalized()
		_left_from = at
	else:
		string.release()
		# it falls on its way, and its point goes down with it
		var flown: float = time - release
		var pace: Vector3 = _way * SPEED + Vector3.DOWN * GRAVITY * flown
		at = _left_from + (_way * SPEED + Vector3.DOWN * GRAVITY * 0.5 * flown) * flown
		arrow.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, pace.normalized())), at)
		return
	arrow.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, _way)), at)


## Out of the quiver, beside the leg, then on the bow; `part` from 0 to 1.
func _get_way_to_bow(at: Vector3, part: float) -> Vector3:
	var out: Vector3 = -_quiver.global_basis.y.normalized()
	var aside: Vector3 = (_model.global_basis.orthonormalized() * ASIDE).normalized()
	var on_bow: Vector3 = (string.get_arrow_rest() - at).normalized()
	if part < 0.5:
		return out.slerp(aside, smoothstep(0.15, 0.5, part))
	return aside.slerp(on_bow, smoothstep(0.5, 1.0, part))
