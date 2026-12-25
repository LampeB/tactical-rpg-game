extends GutTest
## A sound heard again is never quite the same
## (docs/decisions/2026-12-25-varied-clicks-and-hits.md).

const HIT := "slash"
const CLICK := "button_click"
const LONG_SPELL := "ice_spell"
const PLAYS := 40

var _volumes: Dictionary = {}


func before_each() -> void:
	_volumes = AudioManager._sfx_volume_db
	AudioManager._sfx_volume_db = {}


func after_each() -> void:
	get_tree().paused = false
	AudioManager._sfx_volume_db = _volumes
	for player in AudioManager._sfx_pool:
		player.stop()


func test_the_lists_only_name_known_sounds() -> void:
	for key in AudioManager.SFX_VARIED + AudioManager.SFX_RISING:
		assert_true(AudioManager.SFX.has(key), key)


func test_every_version_is_there_and_lasts_about_as_long() -> void:
	for key in AudioManager.SFX_VARIED:
		var length: float = (load(AudioManager.SFX[key]) as AudioStream).get_length()
		for version in range(1, AudioManager.SFX_VERSION_COUNT):
			var path: String = AudioManager.get_sfx_version_path(key, version)
			assert_true(ResourceLoader.exists(path), path)
			assert_almost_eq((load(path) as AudioStream).get_length(), length,
				length * 0.25 + 0.07, path)


func test_a_version_never_comes_twice_in_a_row() -> void:
	var heard: Dictionary[AudioStream, bool] = {}
	var last: AudioStream = null
	for i in range(PLAYS):
		var stream: AudioStream = _play(HIT).stream
		assert_ne(stream, last)
		last = stream
		heard[stream] = true
	assert_eq(heard.size(), AudioManager.SFX_VERSION_COUNT)


func test_pitch_and_volume_change_within_their_limits() -> void:
	var pitches: Dictionary[float, bool] = {}
	var volumes: Dictionary[float, bool] = {}
	var level: float = AudioManager.SFX_LEVEL_DB[HIT]
	for i in range(PLAYS):
		var player: AudioStreamPlayer = _play(HIT)
		pitches[player.pitch_scale] = true
		volumes[player.volume_db] = true
		assert_almost_eq(player.pitch_scale, 1.0, AudioManager.SFX_VARIED_PITCH_SPREAD + 0.001)
		assert_between(player.volume_db, level - AudioManager.SFX_VOLUME_DROP_DB - 0.01, level + 0.01)
	assert_gt(pitches.size(), PLAYS / 2)
	assert_gt(volumes.size(), PLAYS / 2)


func test_the_other_sounds_change_a_little_in_pitch() -> void:
	var pitches: Dictionary[float, bool] = {}
	for i in range(PLAYS):
		var pitch: float = _play("menu_close").pitch_scale
		pitches[pitch] = true
		assert_almost_eq(pitch, 1.0, AudioManager.SFX_PITCH_SPREAD + 0.001)
	assert_gt(pitches.size(), PLAYS / 2)


func test_a_click_and_a_hit_start_at_once() -> void:
	for key: String in [CLICK, HIT]:
		var player: AudioStreamPlayer = _play(key)
		assert_true(player.playing, key)
		assert_gt(player.volume_db, AudioManager.SFX_LEVEL_DB[key] - AudioManager.SFX_VOLUME_DROP_DB - 0.5, key)


func test_a_long_spell_rises() -> void:
	var player: AudioStreamPlayer = _play(LONG_SPELL)
	assert_eq(player.volume_linear, 0.0)
	await wait_seconds(AudioManager.SFX_RISE_MAX + 0.1)
	assert_gt(player.volume_db, AudioManager.SFX_LEVEL_DB[LONG_SPELL] - AudioManager.SFX_VOLUME_DROP_DB - 0.5)


func test_a_hit_falls_at_its_end() -> void:
	var player: AudioStreamPlayer = _play(HIT)
	await wait_seconds(player.stream.get_length() / player.pitch_scale + 0.1)
	assert_almost_eq(player.volume_linear, 0.0, 0.001)


func test_a_late_sound_falls_before_its_shortened_end() -> void:
	var player: AudioStreamPlayer = _play("quest_complete")
	var length: float = player.stream.get_length() - AudioManager.SFX_START["quest_complete"]
	await wait_seconds(length / player.pitch_scale + 0.05)
	assert_almost_eq(player.volume_linear, 0.0, 0.001)


func test_an_item_moved_in_a_menu_falls_at_its_end() -> void:
	get_tree().paused = true
	var player: AudioStreamPlayer = _play("item_rotate")  # always long enough to fall
	var length: float = player.stream.get_length() / player.pitch_scale
	await get_tree().create_timer(length + 0.1, true).timeout
	assert_almost_eq(player.volume_linear, 0.0, 0.001)


func test_a_long_frame_does_not_silence_a_sound() -> void:
	OS.delay_msec(700)
	var player: AudioStreamPlayer = _play(HIT)
	await wait_process_frames(2)
	assert_gt(player.volume_db, AudioManager.SFX_LEVEL_DB[HIT] - AudioManager.SFX_VOLUME_DROP_DB - 0.5)


func test_a_player_taken_again_forgets_the_fall_of_its_last_sound() -> void:
	var slot: int = AudioManager._sfx_next
	_play(HIT)
	AudioManager._sfx_next = slot
	var player: AudioStreamPlayer = _play(CLICK)
	var volume_db: float = player.volume_db
	await wait_seconds(0.8)
	assert_eq(player.volume_db, volume_db)


func _play(key: String) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioManager._sfx_pool[AudioManager._sfx_next]
	AudioManager.play_sfx(key)
	return player
