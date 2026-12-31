class_name Footsteps
extends Node
## The steps of the party. No two are alike: the sound, its pitch, its volume, a small
## delay and how it rises and falls change each time
## (docs/decisions/2026-12-24-steps-and-ambience.md).

const STONE := &"stone"
const DIRT := &"dirt"
const WOOD := &"wood"
const RUG := &"rug"

const _DIR := "res://assets/audio/sfx/steps/%s_%d.ogg"
const COUNTS: Dictionary[StringName, int] = {STONE: 10, DIRT: 5, WOOD: 5, RUG: 5}
## Three heroes, two or three steps a second each, a quarter of a second long.
const POOL_SIZE := 6

const FOLLOWER_DB := -7.0  ## Volume of the heroes behind, next to the leader's
const VOLUME_SPREAD_DB := 2.5
const PITCH_MIN := 0.88
const PITCH_MAX := 1.12
## Seconds. A step lasts a quarter of a second: longer times would erase it.
const LEADER_DELAY_MAX := 0.03
const FOLLOWER_DELAY_MAX := 0.12
const ATTACK_MIN := 0.005
const ATTACK_MAX := 0.05
const ATTACK_FROM := 0.4  ## Part of the volume a step starts at
const RELEASE_MIN := 0.06
const RELEASE_MAX := 0.18

var _streams: Dictionary[StringName, Array] = {}  ## floor -> its sounds, loaded once
var _players: Array[AudioStreamPlayer] = []
var _envelopes: Array[Tween] = []
var _next: int = 0
var _last: Dictionary[StringName, int] = {}  ## floor -> sound played last


func setup(bus: StringName) -> void:
	for floor_kind in COUNTS:
		var streams: Array[AudioStream] = []
		for i in range(COUNTS[floor_kind]):
			streams.append(load(_DIR % [floor_kind, i]))
		_streams[floor_kind] = streams
	for i in range(POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.bus = bus
		add_child(player)
		_players.append(player)
		_envelopes.append(null)


func play(floor_kind: StringName, is_leader: bool) -> void:
	if not COUNTS.has(floor_kind):
		DebugLogger.log_warn("No step sound for this floor: %s" % floor_kind, "Audio")
		return
	var sound: int = SoundEnvelope.pick_other(COUNTS[floor_kind], _last.get(floor_kind, -1))
	_last[floor_kind] = sound
	var slot: int = _next
	_next = (_next + 1) % POOL_SIZE
	var player: AudioStreamPlayer = _players[slot]
	if _envelopes[slot]:
		_envelopes[slot].kill()
	player.stop()
	player.stream = _streams[floor_kind][sound]
	player.pitch_scale = randf_range(PITCH_MIN, PITCH_MAX)
	var volume_db: float = randf_range(-VOLUME_SPREAD_DB, VOLUME_SPREAD_DB)
	if not is_leader:
		volume_db += FOLLOWER_DB
	var delay: float = randf_range(0.0, LEADER_DELAY_MAX if is_leader else FOLLOWER_DELAY_MAX)
	_envelopes[slot] = create_tween()
	_envelopes[slot].tween_interval(delay)
	_envelopes[slot].tween_callback(_start.bind(slot, volume_db))


func _start(slot: int, volume_db: float) -> void:
	_envelopes[slot] = SoundEnvelope.play(_players[slot], volume_db,
		randf_range(ATTACK_MIN, ATTACK_MAX), randf_range(RELEASE_MIN, RELEASE_MAX), ATTACK_FROM)
