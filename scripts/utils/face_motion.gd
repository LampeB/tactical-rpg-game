class_name FaceMotion
extends Node
## The face of a character: it blinks, looks around, speaks and shows a mood. A VoxelGen head
## carries its drawings as `face_<eyes|brow|mouth>_*` nodes (library/alive.py); this one
## shows one of each at a time.

enum Mood { REST, ANGRY, SAD, HAPPY, SURPRISED, HURT, ASLEEP }

## Mood -> eyelids, brows, mouth.
const _LOOKS: Dictionary = {
	Mood.REST: ["open", "rest", "rest"],
	Mood.ANGRY: ["half", "angry", "grin"],
	Mood.SAD: ["half", "sad", "rest"],
	Mood.HAPPY: ["open", "up", "smile"],
	Mood.SURPRISED: ["wide", "up", "round"],
	Mood.HURT: ["closed", "angry", "open"],
	Mood.ASLEEP: ["closed", "rest", "rest"],
}
const _SPEECH: Array[String] = ["small", "open", "small", "round", "rest", "open", "small", "grin", "round", "small", "open", "rest"]
## The face of an animation of the body (data/animations/), for as long as it lasts.
const _CLIP_MOODS: Dictionary = {"attack_heavy": Mood.ANGRY, "attack_slash": Mood.ANGRY,
	"attack_slash_back": Mood.ANGRY, "bow_shot": Mood.ANGRY, "defend": Mood.ANGRY, "hurt": Mood.HURT}
const SYLLABLES := 8.5   ## Per second.
## Seconds between two blinks, and how long the eyes are half closed, closed, half closed.
const BLINK_EVERY := Vector2(1.8, 5.0)
const BLINK := [0.05, 0.13, 0.18]
const GLANCE_EVERY := Vector2(1.2, 4.0)
const AHEAD := 1
## Seconds a welcome lasts: the smile, the word.
const SMILE := 3.0
const WORD := 1.6

## The mood it comes back to.
var resting: Mood = Mood.REST:
	set(value):
		resting = value
		_mood = value
		_mood_left = 0.0

var _drawings: Dictionary = {"eyes": {}, "brow": {}, "mouth": {}}  ## kind -> name -> MeshInstance3D
var _mood: Mood = Mood.REST
var _mood_left: float = 0.0
var _speech_left: float = 0.0
var _clock: float = 0.0
var _next_blink: float = randf_range(BLINK_EVERY.x, BLINK_EVERY.y)
var _next_glance: float = randf_range(GLANCE_EVERY.x, GLANCE_EVERY.y)
var _gaze: int = AHEAD
var _shown: Dictionary = {}  ## kind -> the drawing shown


## Brings the face of a VoxelGen model to life; does nothing on a model without drawings.
static func add_to(model: Node3D) -> FaceMotion:
	var found: Array[Node] = model.find_children("face_*_*", "MeshInstance3D", true, false)
	if found.is_empty() or model.has_node("FaceMotion"):
		return null
	var face := FaceMotion.new()
	face.name = "FaceMotion"
	for i in range(found.size()):
		var kind: String = String(found[i].name).get_slice("_", 1)
		var drawing: String = String(found[i].name).trim_prefix("face_%s_" % kind)
		if face._drawings.has(kind):
			face._drawings[kind][drawing] = found[i]
	model.add_child(face)
	face._draw()
	return face


## The face of a model, or null.
static func of(model: Node) -> FaceMotion:
	return model.get_node_or_null("FaceMotion") as FaceMotion if model else null


## Shows a mood for `seconds`, then the resting one again.
func feel(mood: Mood, seconds: float) -> void:
	_mood = mood
	_mood_left = seconds
	_draw()


## A keeper's welcome: a smile and a word.
func greet() -> void:
	feel(Mood.HAPPY, SMILE)
	speak(WORD)


## Moves the mouth for `seconds`.
func speak(seconds: float) -> void:
	_speech_left = seconds


## A fighter shouts as they strike, says a spell, and closes their eyes when they fall.
func follow_clip(clip: String, length: float) -> void:
	_speech_left = 0.0
	resting = Mood.ASLEEP if clip == "death" else Mood.REST
	if _CLIP_MOODS.has(clip):
		feel(_CLIP_MOODS[clip], length)
	elif clip == "cast":
		speak(length)


func _process(delta: float) -> void:
	_clock += delta
	if _mood_left > 0.0:
		_mood_left -= delta
		if _mood_left <= 0.0:
			_mood = resting
	_speech_left = maxf(_speech_left - delta, 0.0)
	if _clock > _next_blink + float(BLINK[2]):
		_next_blink = _clock + randf_range(BLINK_EVERY.x, BLINK_EVERY.y)
	if _clock > _next_glance:
		_next_glance = _clock + randf_range(GLANCE_EVERY.x, GLANCE_EVERY.y)
		# mostly ahead
		_gaze = [AHEAD, AHEAD, AHEAD, 0, 2].pick_random()
	_draw()


func _draw() -> void:
	var look: Array = _LOOKS[_mood]
	var lids: String = look[0]
	var blink: float = _clock - _next_blink
	if blink >= 0.0 and lids in ["open", "half"]:
		lids = "closed" if blink > float(BLINK[0]) and blink < float(BLINK[1]) else "half"
	var mouth: String = look[2]
	if _speech_left > 0.0:
		mouth = _SPEECH[int(_clock * SYLLABLES) % _SPEECH.size()]
	_show("eyes", "%s_%d" % [lids, AHEAD if lids == "closed" else _gaze])
	_show("brow", look[1])
	_show("mouth", mouth)


func _show(kind: String, wanted: String) -> void:
	if _shown.get(kind) == wanted:
		return
	_shown[kind] = wanted
	var drawings: Dictionary = _drawings[kind]
	for drawing in drawings:
		var mesh: MeshInstance3D = drawings[drawing]
		mesh.visible = drawing == wanted
