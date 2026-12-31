class_name BowString
extends Node
## Draws a bow: its string follows the fist, its limbs bend, and it hums when the arrow leaves.
## For the bows of VoxelGen, whose limbs and half strings are parts of their own
## (library/hero_weapons.py). Lives in the bow it moves.

## How far the limbs turn for a metre of draw, in radians.
const BEND := 0.42
const HUM := 38.0  ## Radians per second of the string that comes back.
const HUM_SIZE := 0.035
const HUM_FADE := 14.0

var _limbs: Array[Node3D] = []
var _halves: Array[Node3D] = []
var _length: float
var _middle: Vector3  ## Of the string at rest, in the space of the bow.
var _pull := Vector3.ZERO  ## From there to the fist.
var _held: bool = false
var _since: float = 0.0
var _bow: Node3D


## Null on a weapon without a string of its own.
static func add_to(weapon: Node3D) -> BowString:
	var string := BowString.new()
	for end: String in ["up", "down"]:
		var limb: Node3D = weapon.find_child("limb_" + end, true, false) as Node3D
		var half: Node3D = weapon.find_child("string_" + end, true, false) as Node3D
		if limb == null or half == null:
			string.free()
			return null
		string._limbs.append(limb)
		string._halves.append(half)
	string._bow = string._limbs[0].get_parent() as Node3D
	var tip: Vector3 = string._limbs[0].transform * string._halves[0].position
	var foot: Vector3 = string._limbs[1].transform * string._halves[1].position
	string._middle = (tip + foot) * 0.5
	string._length = tip.distance_to(foot) * 0.5
	weapon.add_child(string)
	return string


## Here and not before: a node with a _process starts it when it becomes ready.
func _ready() -> void:
	set_process(false)


## The place of the notch, in the world.
func get_notch() -> Vector3:
	return _bow.global_transform * (_middle + _pull)


## The string goes to a point of the world.
func pull_to(point: Vector3) -> void:
	_held = true
	_pull = _bow.global_transform.affine_inverse() * point - _middle
	_shape()


func release() -> void:
	if _held:
		_held = false
		_since = 0.0
		_pull = Vector3.ZERO
		_shape()
		set_process(true)


func _process(delta: float) -> void:
	if _held:
		return
	_since += delta
	var left: float = exp(-_since * HUM_FADE)
	_pull = Vector3(0, 0, HUM_SIZE * left * sin(_since * HUM))
	if left < 0.01:
		_pull = Vector3.ZERO
		set_process(false)
	_shape()


func _shape() -> void:
	var notch: Vector3 = _middle + _pull
	for i in range(2):
		var up: float = 1.0 if i == 0 else -1.0
		_limbs[i].rotation.x = up * BEND * _pull.z
		var way: Vector3 = _limbs[i].transform.affine_inverse() * notch - _halves[i].position
		var turn := Basis(Quaternion(Vector3.DOWN * up, way.normalized()))
		_halves[i].transform.basis = turn * Basis.from_scale(Vector3(1, way.length() / _length, 1))
