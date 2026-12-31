class_name BlowSounds
extends Node
## The sound of a blow, in layers played together: the weapon cutting the air, the blow
## itself, what it lands on, and the voice of the one hit. No two are alike: the
## recording, its pitch, its volume and its end change each time
## (docs/decisions/2026-12-31-layered-fight-sounds.md). FighterSounds says who has what.

## The weapon in the air.
const BLADE := &"blade"
const DAGGER := &"dagger"
const HEAVY := &"heavy"
const STAFF := &"staff"
const BODY := &"body"  ## A beast that throws itself at its prey
## The blow.
const CUT := &"cut"
const CRUSH := &"crush"
const BITE := &"bite"
## What it lands on.
const FLESH := &"flesh"
const METAL := &"metal"
const BONE := &"bone"
const WOOD := &"wood"
const SLIME := &"slime"
const SPIRIT := &"spirit"

const _LAYER := "res://assets/audio/sfx/blows/%s_%s_%d.ogg"
const LAYER_VERSIONS := 4
const _HURT := "res://assets/audio/sfx/voices/%s_hurt_%d.ogg"
const HURT_VERSIONS := 3
const _DEATH := "res://assets/audio/sfx/voices/%s_death.ogg"

## A swing, a blow in two layers and a voice, twice over (a skill on several targets).
const POOL_SIZE := 10
## dB. Every file is at the same loudness (-18 LUFS): these are the levels of the layers.
const SWING_DB := -2.0
const EDGE_DB := 1.0
const TARGET_DB := 3.0
const VOICE_DB := 1.5
const VOLUME_DROP_DB := 2.5  ## Only downwards
const PITCH_SPREAD := 0.09
const VOICE_PITCH_SPREAD := 0.05
## Seconds. The loudest moment of a swing in its file, and how long before the blow it is heard.
const SWING_PEAK := 0.12
const SWING_BEFORE_HIT := 0.05
## The voice answers the blow.
const VOICE_DELAY_MIN := 0.05
const VOICE_DELAY_MAX := 0.11
## The end falls over a random part of the sound.
const FALL_PART_MIN := 0.1
const FALL_PART_MAX := 0.5

var _recordings: Dictionary[String, AudioStream] = {}  ## By path, kept once heard
var _players: Array[AudioStreamPlayer] = []
var _envelopes: Array[Tween] = []
var _next: int = 0
var _last: Dictionary[String, int] = {}  ## layer -> version played last


func setup(bus: StringName) -> void:
	for i in range(POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.bus = bus
		add_child(player)
		_players.append(player)
		_envelopes.append(null)


## The weapon cuts the air, `lead` seconds before the blow lands.
func play_swing(swing: StringName, lead: float) -> void:
	var wait: float = lead - SWING_BEFORE_HIT - SWING_PEAK
	_play(_pick("swing", swing), SWING_DB, PITCH_SPREAD, maxf(wait, 0.0), maxf(-wait, 0.0))


func play_blow(edge: StringName, target: StringName) -> void:
	_play(_pick("edge", edge), EDGE_DB, PITCH_SPREAD)
	_play(_pick("body", target), TARGET_DB, PITCH_SPREAD)


func play_voice(voice: StringName, is_death: bool) -> void:
	var path: String = _DEATH % voice
	if not is_death:
		path = _HURT % [voice, _pick_version("hurt_" + voice, HURT_VERSIONS)]
	_play(path, VOICE_DB, VOICE_PITCH_SPREAD, randf_range(VOICE_DELAY_MIN, VOICE_DELAY_MAX))


static func layer_path(layer: String, kind: StringName, version: int) -> String:
	return _LAYER % [layer, kind, version]


static func voice_paths(voice: StringName) -> Array[String]:
	var paths: Array[String] = [_DEATH % voice]
	for i in range(HURT_VERSIONS):
		paths.append(_HURT % [voice, i])
	return paths


func _pick(layer: String, kind: StringName) -> String:
	return layer_path(layer, kind, _pick_version("%s_%s" % [layer, kind], LAYER_VERSIONS))


func _pick_version(sound: String, count: int) -> int:
	_last[sound] = SoundEnvelope.pick_other(count, _last.get(sound, -1))
	return _last[sound]


func _play(path: String, volume_db: float, spread: float, delay: float = 0.0,
		from: float = 0.0) -> void:
	var slot: int = _next
	_next = (_next + 1) % POOL_SIZE
	if _envelopes[slot]:
		_envelopes[slot].kill()
	var player: AudioStreamPlayer = _players[slot]
	player.stop()
	if not _recordings.has(path):
		_recordings[path] = load(path)
	player.stream = _recordings[path]
	player.pitch_scale = randf_range(1.0 - spread, 1.0 + spread)
	var volume: float = volume_db - randf_range(0.0, VOLUME_DROP_DB)
	if delay <= 0.0:
		_start(slot, volume, from)
		return
	_envelopes[slot] = create_tween()
	_envelopes[slot].tween_interval(delay)
	_envelopes[slot].tween_callback(_start.bind(slot, volume, from))


func _start(slot: int, volume_db: float, from: float) -> void:
	var player: AudioStreamPlayer = _players[slot]
	var length: float = (player.stream.get_length() - from) / player.pitch_scale
	_envelopes[slot] = SoundEnvelope.play(player, volume_db, 0.0,
		length * randf_range(FALL_PART_MIN, FALL_PART_MAX), 1.0, from)
