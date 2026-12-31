class_name SoundSpot
extends AudioStreamPlayer3D
## A thing that is heard where it stands (fountain, leaves, fire, sea...): louder as the
## party comes close, silent far away
## (docs/decisions/2026-12-31-layered-fight-sounds.md).

const _DIR := "res://assets/audio/ambient/spots/%s.ogg"
## Sound of each kind: its file, its volume in dB `near` metres away, how far it reaches,
## and how high it sits. Every file is at the same loudness (-20 LUFS).
const KINDS: Dictionary[String, Dictionary] = {
	"fountain": {"file": "fountain", "db": -2.0, "near": 5.0, "reach": 24.0, "up": 1.0},
	"great_tree": {"file": "leaves", "db": -5.0, "near": 6.0, "reach": 20.0, "up": 5.0},
	"tavern": {"file": "tavern", "db": -4.0, "near": 5.0, "reach": 20.0, "up": 1.0},
	"campfire": {"file": "fire", "db": 0.0, "near": 4.0, "reach": 14.0, "up": 0.4},
	"forge": {"file": "fire", "db": -2.0, "near": 4.0, "reach": 12.0, "up": 1.0},
	"sea": {"file": "waves", "db": -3.0, "near": 7.0, "reach": 34.0, "up": 0.0},
}
const FADE := 1.5  ## Seconds to come in

var _level_db: float = 0.0


## Gives its sound to a placed piece; nothing for the ones that make none.
static func give_sound(piece: String, node: Node3D) -> void:
	if KINDS.has(piece):
		node.add_child(make(piece))


static func make(kind: String) -> SoundSpot:
	var spec: Dictionary = KINDS[kind]
	var spot := SoundSpot.new()
	var recording: AudioStreamOggVorbis = load(_DIR % spec["file"])
	recording.loop = true
	spot.stream = recording
	spot.bus = &"Ambient"
	spot._level_db = spec["db"]
	spot.unit_size = spec["near"]
	spot.max_distance = spec["reach"]
	spot.position.y = spec["up"]
	return spot


## Also when its scene comes back: a scene left for another one is out of the tree, and silent.
func _enter_tree() -> void:
	_begin.call_deferred()


## A dungeon room not found yet, or left out of a fight, is hidden: it is not heard either.
func _notification(what: int) -> void:
	if what != NOTIFICATION_VISIBILITY_CHANGED:
		return
	if is_visible_in_tree():
		_begin.call_deferred()
	else:
		stop()


func _begin() -> void:
	if playing or not is_inside_tree() or not is_visible_in_tree():
		return
	play(randf_range(0.0, stream.get_length()))
	var volume: float = db_to_linear(_level_db)
	volume_linear = 0.0
	create_tween().tween_property(self, "volume_linear", volume, FADE)
