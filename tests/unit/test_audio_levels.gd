extends GutTest
## Volume and start of each sound (docs/decisions/2026-12-24-sound-levels.md).

const KEY := "fire_spell"

var _volumes: Dictionary = {}


func before_each() -> void:
	_volumes = AudioManager._sfx_volume_db
	AudioManager._sfx_volume_db = {}


func after_each() -> void:
	AudioManager._sfx_volume_db = _volumes


func test_the_tables_only_name_known_sounds() -> void:
	for key: String in AudioManager.SFX_LEVEL_DB:
		assert_true(AudioManager.SFX.has(key), key)
	for key: String in AudioManager.SFX_START:
		assert_true(AudioManager.SFX.has(key), key)


func test_a_late_sound_starts_inside_its_file() -> void:
	for key: String in AudioManager.SFX_START:
		var stream: AudioStream = load(AudioManager.SFX[key])
		assert_between(AudioManager.SFX_START[key], 0.0, stream.get_length() * 0.5, key)


func test_a_sound_plays_at_its_level_from_its_start() -> void:
	var player: AudioStreamPlayer = AudioManager._sfx_pool[AudioManager._sfx_next]
	AudioManager.play_sfx(KEY)
	assert_gte(player.get_playback_position(), AudioManager.SFX_START[KEY] - 0.01)
	await wait_seconds(AudioManager.SFX_RISE_MAX + 0.1)
	assert_between(player.volume_db,
		AudioManager.SFX_LEVEL_DB[KEY] - AudioManager.SFX_VOLUME_DROP_DB - 0.01,
		AudioManager.SFX_LEVEL_DB[KEY] + 0.01)
	player.stop()


func test_a_volume_set_in_the_sound_editor_wins() -> void:
	AudioManager.set_sfx_volume_db(KEY, 3.0)
	assert_eq(AudioManager.get_sfx_volume_db(KEY), 3.0)


func test_every_sound_has_a_level() -> void:
	for key: String in AudioManager.SFX:
		assert_true(AudioManager.SFX_LEVEL_DB.has(key), key)
