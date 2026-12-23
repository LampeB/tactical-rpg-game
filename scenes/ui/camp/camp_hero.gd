extends Node3D
## One hero at the camp: body, stand-in clothes, resting pose, breathing.

const _Outfit := preload("res://scenes/ui/camp/camp_outfit.gd")

const PART_NAMES: Array[String] = ["Hip", "Chest", "Neck", "Head", "LeftArm", "LeftForearm",
	"RightArm", "RightForearm", "LeftThigh", "LeftLeg", "RightThigh", "RightLeg",
	"LeftFoot", "RightFoot"]
const _RIM_COLOR := Color("9db8ff")
const _RIM_FOCUSED := 5.0
const _RIM_RESTING := 1.2
const _SEAT_LIFT := 0.1

## Joint angles at rest, in degrees.
const _RESTS := {
	"warrior": {"RightArm": Vector3(-14, 0, 6), "RightForearm": Vector3(-42, 0, 8),
		"LeftArm": Vector3(8, 0, -5), "LeftForearm": Vector3(-20, 0, -6),
		"LeftThigh": Vector3(-6, 0, 5), "RightThigh": Vector3(4, 0, -5)},
	"mage": {"LeftThigh": Vector3(-84, 0, 9), "RightThigh": Vector3(-84, 0, -9),
		"LeftLeg": Vector3(78, 0, 0), "RightLeg": Vector3(86, 0, 0),
		"LeftArm": Vector3(-38, 0, 4), "RightArm": Vector3(-38, 0, -4),
		"LeftForearm": Vector3(-30, 0, -14), "RightForearm": Vector3(-30, 0, 14)},
	"rogue": {"RightArm": Vector3(14, 0, -30), "RightForearm": Vector3(-20, 0, 74),
		"LeftArm": Vector3(-6, 0, -4), "LeftForearm": Vector3(-16, 0, -6),
		"LeftThigh": Vector3(-14, 0, 7), "LeftLeg": Vector3(16, 0, 0),
		"RightThigh": Vector3(3, 0, -5)},
}
## Short move when the hero is chosen or gets a new item.
const _STRIKES := {
	"warrior": {"RightArm": Vector3(-150, 0, -24), "RightForearm": Vector3(-26, 0, 0),
		"LeftArm": Vector3(14, 0, 22), "LeftForearm": Vector3(-64, 0, -14)},
	"mage": {"RightArm": Vector3(-70, 0, -30), "RightForearm": Vector3(-34, 0, 0),
		"LeftArm": Vector3(-70, 0, 30), "LeftForearm": Vector3(-34, 0, 0)},
	"rogue": {"LeftArm": Vector3(-96, 0, 18), "LeftForearm": Vector3(-28, 0, 0)},
}

## The camera is on this hero.
var focused: bool = false

var _hero_id: String = ""
var _parts: Dictionary = {}  ## part name -> Node3D
var _rim: SpotLight3D
var _clock: float = 0.0
var _phase: float = 0.0
var _strike_tween: Tween = null


## `seat` is the height of what the hero sits on, 0 when standing.
func setup(hero: CharacterData, phase: float, seat: float) -> void:
	_hero_id = hero.id
	_phase = phase
	var model: Node3D = make_body(hero)
	add_child(model)
	_parts = _find_parts(model)
	_pose(_RESTS.get(_hero_id, {}))
	if seat > 0.0 and _parts.has("Hip"):
		_parts["Hip"].position.y = seat + _SEAT_LIFT
	_add_rim_light()


## The hero's model in their stand-in clothes, arms down.
static func make_body(hero: CharacterData) -> Node3D:
	var model: Node3D = CSGCharacterFactory.create_from_character(hero)
	for label in model.find_children("*", "Label3D", true, false):
		(label as Label3D).visible = false
	var parts: Dictionary = _find_parts(model)
	if parts.size() == PART_NAMES.size():
		_Outfit.dress(hero.id, parts)
	return model


static func _find_parts(model: Node3D) -> Dictionary:
	var parts: Dictionary = {}
	for part in PART_NAMES:
		var node: Node3D = model.find_child(part, true, false) as Node3D
		if node:
			parts[part] = node
	return parts


func strike() -> void:
	var pose: Dictionary = _STRIKES.get(_hero_id, {})
	if pose.is_empty() or _parts.size() < PART_NAMES.size():
		return
	if _strike_tween:
		_strike_tween.kill()
	var rest: Dictionary = _RESTS[_hero_id]
	_strike_tween = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for part in pose:
		_strike_tween.tween_property(_parts[part], "rotation_degrees", pose[part], 0.22)
	for part in pose:
		var back: Vector3 = rest.get(part, Vector3.ZERO)
		_strike_tween.tween_property(_parts[part], "rotation_degrees", back, 0.5).set_delay(0.57)


func _pose(angles: Dictionary) -> void:
	for part in angles:
		if _parts.has(part):
			_parts[part].rotation_degrees = angles[part]


func _add_rim_light() -> void:
	_rim = SpotLight3D.new()
	_rim.light_color = _RIM_COLOR
	_rim.light_energy = _RIM_RESTING
	_rim.spot_range = 5.0
	_rim.spot_angle = 32.0
	add_child(_rim)
	_rim.top_level = true
	_rim.look_at_from_position(global_position + Vector3(-0.9, 2.5, -1.5),
		global_position + Vector3(0, 1.1, 0))


func _process(delta: float) -> void:
	_clock += delta
	_rim.light_energy = lerpf(_rim.light_energy,
		_RIM_FOCUSED if focused else _RIM_RESTING, minf(1.0, delta * 4.0))
	if not _parts.has("Chest") or not _parts.has("Head"):
		return
	var breath: float = sin(_clock * 1.7 + _phase * 1.9)
	var lean: float = 9.0 if _hero_id == "mage" else 2.0
	_parts["Chest"].rotation_degrees.x = lean + breath * 1.6
	var glance: float = 3.0 if focused else 13.0
	_parts["Head"].rotation_degrees = Vector3(-breath * 1.2,
		sin(_clock * 0.45 + _phase * 2.2) * glance, 0)
