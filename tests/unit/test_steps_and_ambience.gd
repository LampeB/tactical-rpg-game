extends GutTest
## Steps, ambiences and quiet music (docs/decisions/2026-12-24-steps-and-ambience.md).

const _Hub := preload("res://scenes/hub/hub.gd")
const _Player := preload("res://scenes/dungeon_world/dungeon_player.gd")

var _steps: Footsteps


func before_each() -> void:
	_steps = Footsteps.new()
	add_child_autofree(_steps)
	_steps.setup(&"Steps")


func after_each() -> void:
	AudioManager._is_fight_won = false
	AudioManager.stop_ambient(0.01)
	AudioManager.stop_music(0.01)
	await wait_seconds(0.05)


func test_every_floor_has_its_sounds() -> void:
	for floor_kind: StringName in Footsteps.COUNTS:
		for i in range(Footsteps.COUNTS[floor_kind]):
			assert_true(ResourceLoader.exists(Footsteps._DIR % [floor_kind, i]), "%s %d" % [floor_kind, i])


func test_a_step_never_repeats_the_one_before() -> void:
	var last: int = -1
	for i in range(100):
		var sound: int = SoundEnvelope.pick_other(5, last)
		assert_between(sound, 0, 4)
		assert_ne(sound, last)
		last = sound


func test_a_step_is_heard_then_dies_out() -> void:
	_steps.play(Footsteps.WOOD, true)
	await wait_seconds(0.1)
	assert_true(_steps._players[0].playing)
	await wait_seconds(0.5)
	assert_almost_eq(_steps._players[0].volume_linear, 0.0, 0.01)


func test_the_steps_behind_are_softer() -> void:
	assert_lt(Footsteps.FOLLOWER_DB + Footsteps.VOLUME_SPREAD_DB, -Footsteps.VOLUME_SPREAD_DB)


func test_walking_puts_a_foot_down_at_each_half_cycle() -> void:
	var animator: ModelAnimator = _make_animator()
	watch_signals(animator)
	animator.set_walking(true)
	for i in range(100):
		animator._process(0.02)
	# 2 s at 8 radians per second, a foot every PI
	assert_eq(get_signal_emit_count(animator, "stepped"), 5)


func test_standing_makes_no_step() -> void:
	var animator: ModelAnimator = _make_animator()
	watch_signals(animator)
	for i in range(100):
		animator._process(0.02)
	assert_signal_not_emitted(animator, "stepped")


func test_a_held_party_is_silent() -> void:
	var player: CharacterBody3D = autofree(_Player.new())
	var next: int = AudioManager._footsteps._next
	player.set_physics_process(false)
	player._on_stepped(true)
	assert_eq(AudioManager._footsteps._next, next)
	player.set_physics_process(true)
	player._on_stepped(true)
	assert_ne(AudioManager._footsteps._next, next)


func test_the_floor_of_the_village() -> void:
	assert_eq(_Hub.floor_kind(Vector3.ZERO, false), Footsteps.STONE)
	assert_eq(_Hub.floor_kind(_Hub.SPAWN, false), Footsteps.DIRT)
	assert_eq(_Hub.floor_kind(Vector3(15.0, 0.0, 9.0), true), Footsteps.WOOD)


func test_every_place_has_its_ambience_and_music() -> void:
	for place: String in AudioManager.PLACE_MUSIC:
		assert_true(AudioManager.AMBIENT.has(place), place)
		var music: String = AudioManager.PLACE_MUSIC[place]
		assert_true(music.is_empty() or AudioManager.MUSIC.has(music), place)
	for key: String in AudioManager.AMBIENT:
		assert_true(AudioManager.AMBIENT_LEVEL_DB.has(key), key)
	for key: String in AudioManager.AMBIENT_DETAILS:
		for detail: String in AudioManager.AMBIENT_DETAILS[key]:
			assert_true(ResourceLoader.exists(AudioManager._DETAIL % detail), detail)


func test_a_place_replaces_the_music_of_the_menu() -> void:
	AudioManager.play_music("main_menu")
	AudioManager.enter_place("dungeon")
	assert_eq(AudioManager._current_music_key, "overworld")
	assert_eq(AudioManager._current_ambient_key, "dungeon")
	assert_true(AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index("Steps"), 0))
	await wait_seconds(AudioManager.CROSSFADE_DURATION + 0.2)
	assert_almost_eq(AudioManager._music_a.volume_db, AudioManager.MUSIC_LEVEL_DB["overworld"], 0.1)
	AudioManager.enter_place("town")
	assert_false(AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index("Steps"), 0))


func test_a_dialogue_lowers_the_quiet_music() -> void:
	AudioManager.enter_place("town")
	await wait_seconds(AudioManager.CROSSFADE_DURATION + 0.2)
	EventBus.dialogue_started.emit("weaver")
	await wait_seconds(0.4)
	assert_lt(AudioManager._music_a.volume_db, AudioManager.MUSIC_LEVEL_DB["overworld"] - 1.0)
	EventBus.dialogue_ended.emit("weaver")
	await wait_seconds(0.6)
	assert_almost_eq(AudioManager._music_a.volume_db, AudioManager.MUSIC_LEVEL_DB["overworld"], 0.1)


func test_the_ambience_stops_for_a_fight_and_comes_back() -> void:
	AudioManager.enter_place("dungeon")
	AudioManager._on_combat_started(null)  # the signal would open the tutorial, which pauses the game
	assert_false(AudioManager._ambience.is_playing())
	await wait_seconds(0.4)
	EventBus.combat_ended.emit(true, [])
	EventBus.loot_screen_shown.emit()
	EventBus.loot_screen_closed.emit()
	assert_true(AudioManager._ambience.is_playing())
	assert_eq(AudioManager._current_music_key, "overworld")


func test_an_ambience_starts_again_under_its_end() -> void:
	AudioManager.play_ambient("town")
	var ambience: Ambience = AudioManager._ambience
	var first: AudioStreamPlayer = ambience._current
	ambience._next_fade = first.stream.get_length()
	ambience._process(0.0)
	assert_ne(ambience._current, first)
	assert_true(first.playing)
	assert_true(ambience._current.playing)
	assert_between(ambience._next_fade, Ambience.FADE_MIN, Ambience.FADE_MAX)


func test_a_distant_sound_comes_with_the_ambience() -> void:
	AudioManager.play_ambient("dungeon")
	AudioManager._ambience._process(Ambience.DETAIL_PAUSE_MAX)
	assert_true(AudioManager._ambience._detail.playing)


func _make_animator() -> ModelAnimator:
	var model := Node3D.new()
	add_child_autofree(model)
	var animator := ModelAnimator.new()
	add_child_autofree(animator)
	animator.setup(model)
	animator.set_process(false)
	return animator
