class_name Ambience
extends Node
## The sound of a place: a long recording that starts again under its own end, and
## distant sounds now and then. Fades and pauses are never the same length
## (docs/decisions/2026-12-24-steps-and-ambience.md).

const _SILENT_DB := -80.0
## The recording starts within its first seconds: far into a long one, starting stalls the game.
const START_MAX := 40.0
## Seconds the recording takes to come in, and to cross its next start.
const FADE_MIN := 2.0
const FADE_MAX := 5.0
## Seconds between two distant sounds, and how they rise and fall.
const DETAIL_PAUSE_MIN := 5.0
const DETAIL_PAUSE_MAX := 16.0
const DETAIL_FADE_MIN := 0.1
const DETAIL_FADE_MAX := 0.5
const DETAIL_DB_MIN := -8.0
const DETAIL_DB_MAX := 0.0
const DETAIL_PITCH_MIN := 0.85
const DETAIL_PITCH_MAX := 1.15

var _current: AudioStreamPlayer  ## The recording heard
var _other: AudioStreamPlayer  ## The one that fades out, or waits
var _detail: AudioStreamPlayer
var _fades: Dictionary[AudioStreamPlayer, Tween] = {}
var _volume_db: float = 0.0
var _details: Array[AudioStream] = []
var _last_detail: int = -1
var _next_fade: float = 0.0
var _detail_in: float = 0.0


func setup(bus: StringName) -> void:
	_current = _make_player(bus)
	_other = _make_player(bus)
	_detail = _make_player(bus)
	set_process(false)


## Replaces what is heard by `stream`, never from the same moment.
func play(stream: AudioStream, volume_db: float, details: Array[AudioStream]) -> void:
	_volume_db = volume_db
	_details = details
	_last_detail = -1
	_detail_in = randf_range(DETAIL_PAUSE_MIN, DETAIL_PAUSE_MAX)
	_fade_out(_detail, DETAIL_FADE_MAX)
	_cross_to(stream, randf_range(0.0, minf(START_MAX, stream.get_length() * 0.5)))
	set_process(true)


## Other distant sounds over the same recording.
func set_details(details: Array[AudioStream]) -> void:
	_details = details
	_last_detail = -1


func stop(fade: float) -> void:
	set_process(false)
	# All of them: in a paused game (tutorial) a player that is heard says it is not playing
	_fade_out(_current, fade)
	_fade_out(_other, fade)
	_fade_out(_detail, fade)


func _process(delta: float) -> void:
	var left: float = _current.stream.get_length() - _current.get_playback_position()
	if left <= _next_fade or not _current.playing:
		_cross_to(_current.stream, 0.0)
	if _details.is_empty():
		return
	_detail_in -= delta
	if _detail_in <= 0.0:
		_play_detail()


func _cross_to(stream: AudioStream, from: float) -> void:
	var fade: float = randf_range(FADE_MIN, FADE_MAX)
	_next_fade = randf_range(FADE_MIN, FADE_MAX)
	_fade_out(_current, fade)
	var old: AudioStreamPlayer = _current
	_current = _other
	_other = old
	_current.stream = stream
	_current.volume_linear = 0.0
	_current.play(from)
	# Sine curves: the two recordings add up to an even volume
	var tween: Tween = _new_fade(_current)
	tween.tween_property(_current, "volume_linear", db_to_linear(_volume_db), fade) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _play_detail() -> void:
	_last_detail = SoundEnvelope.pick_other(_details.size(), _last_detail)
	_kill_fade(_detail)
	_detail.stream = _details[_last_detail]
	_detail.pitch_scale = randf_range(DETAIL_PITCH_MIN, DETAIL_PITCH_MAX)
	_fades[_detail] = SoundEnvelope.play(_detail, randf_range(DETAIL_DB_MIN, DETAIL_DB_MAX),
		randf_range(DETAIL_FADE_MIN, DETAIL_FADE_MAX), randf_range(DETAIL_FADE_MIN, DETAIL_FADE_MAX))
	_detail_in = _detail.stream.get_length() + randf_range(DETAIL_PAUSE_MIN, DETAIL_PAUSE_MAX)


func _fade_out(player: AudioStreamPlayer, fade: float) -> void:
	var tween: Tween = _new_fade(player)
	tween.tween_property(player, "volume_linear", 0.0, fade) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(player.stop)


func _new_fade(player: AudioStreamPlayer) -> Tween:
	_kill_fade(player)
	_fades[player] = create_tween()
	return _fades[player]


func _kill_fade(player: AudioStreamPlayer) -> void:
	if _fades.get(player):
		_fades[player].kill()


func _make_player(bus: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	player.volume_db = _SILENT_DB
	add_child(player)
	return player
