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
	AudioManager._music_pause.stop()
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
	_steps.play(Footsteps.WOOD, true)
	_steps.play(Footsteps.WOOD, false)
	var loudest: Array[float] = [0.0, 0.0]
	for frame in range(20):
		await wait_process_frames(1)
		for i in range(2):
			if _steps._players[i].playing:
				loudest[i] = maxf(loudest[i], _steps._players[i].volume_linear)
	assert_gt(loudest[1], 0.0)
	assert_gt(loudest[0], loudest[1])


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


func test_the_music_of_a_place_goes_on_after_a_fight() -> void:
	AudioManager.enter_place("dungeon")
	AudioManager._music_a.seek(30.0)
	await wait_seconds(0.1)
	AudioManager.play_music("battle")
	assert_lt(AudioManager._music_a.get_playback_position(), 5.0)
	AudioManager.enter_place("dungeon")
	await wait_seconds(0.1)
	assert_gt(AudioManager._music_a.get_playback_position(), 29.0)


func test_the_music_of_a_place_starts_again_after_a_pause() -> void:
	await _end_the_music_of_the_town()
	assert_between(AudioManager._music_pause.time_left,
		AudioManager.MUSIC_PAUSE_MIN - 1.0, AudioManager.MUSIC_PAUSE_MAX)
	AudioManager._music_pause.start(0.05)
	await wait_seconds(0.3)
	assert_true(AudioManager._music_a.playing)
	assert_lt(AudioManager._music_a.get_playback_position(), 1.0)


func test_a_fight_does_not_cut_the_pause_short() -> void:
	await _end_the_music_of_the_town()
	AudioManager.play_music("battle")
	AudioManager.enter_place("town")
	await wait_seconds(AudioManager.CROSSFADE_DURATION + 0.2)
	assert_false(AudioManager._music_a.playing)
	assert_eq(AudioManager._current_music_key, "overworld")
	assert_false(AudioManager._music_pause.is_stopped())


func test_a_third_music_does_not_cut_the_loud_one() -> void:
	AudioManager.play_music("battle")
	await wait_seconds(AudioManager.CROSSFADE_DURATION + 0.2)
	var battle: AudioStreamPlayer = AudioManager._music_a
	AudioManager.play_music("defeat")
	AudioManager.enter_place("dungeon")
	assert_eq(AudioManager._music_b, battle)
	assert_eq(battle.stream, load(AudioManager.MUSIC["battle"]))
	assert_true(battle.playing)


func test_the_main_menu_is_silent_around() -> void:
	AudioManager.enter_place("town")
	add_child_autofree(load("res://scenes/main_menu/main_menu.tscn").instantiate())
	assert_eq(AudioManager._current_ambient_key, "")
	assert_eq(AudioManager._current_music_key, "main_menu")
	assert_eq(AudioManager._place_music_at, 0.0)


func test_the_village_is_heard() -> void:
	var hub: Node3D = load("res://scenes/hub/hub.tscn").instantiate()
	add_child_autofree(hub)
	assert_eq(AudioManager._current_ambient_key, "town")
	AudioManager.play_music("town_shop")
	hub.receive_data({})
	assert_eq(AudioManager._current_music_key, "overworld")
	await wait_process_frames(2)
	assert_eq(hub._player.floor_kind, Footsteps.DIRT)
	var next: int = AudioManager._footsteps._next
	hub._player._lead_animator.stepped.emit()
	assert_ne(AudioManager._footsteps._next, next)


func test_the_tutorial_of_the_first_fight_does_not_keep_the_ambience() -> void:
	GameManager.story_flags.erase(TutorialManager.FLAG_PREFIX + "first_battle")
	AudioManager.enter_place("dungeon")
	AudioManager._music_a.seek(30.0)
	await wait_seconds(0.2)
	EventBus.combat_started.emit(null)
	assert_true(get_tree().paused)
	await get_tree().create_timer(0.5).timeout
	TutorialManager._dismiss()
	assert_false(get_tree().paused)
	assert_gt(AudioManager._place_music_at, 29.0)
	await wait_seconds(0.6)
	assert_false(AudioManager._ambience._current.playing)
	assert_eq(AudioManager._current_music_key, "battle")


func test_a_fight_fled_or_lost_brings_the_place_back() -> void:
	var dungeon: Node3D = load("res://scenes/dungeon_world/dungeon_world.tscn").instantiate()
	dungeon.debug_dungeon_id = ""
	add_child_autofree(dungeon)
	for fled in [true, false]:
		AudioManager.stop_ambient(0.01)
		EventBus.combat_ended.emit(false, [])
		assert_eq(AudioManager._current_music_key, "defeat")
		dungeon._on_combat_ended({"victory": false, "player_fled": fled}, "")
		assert_eq(AudioManager._current_music_key, "overworld")
		assert_eq(AudioManager._current_ambient_key, "dungeon")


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
	assert_false(AudioManager._ambience.is_processing())
	await wait_seconds(0.4)
	EventBus.combat_ended.emit(true, [])
	EventBus.loot_screen_shown.emit()
	EventBus.loot_screen_closed.emit()
	assert_true(AudioManager._ambience.is_processing())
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


func _end_the_music_of_the_town() -> void:
	AudioManager.enter_place("town")
	AudioManager._music_a.seek(AudioManager._music_a.stream.get_length() - 0.1)
	await wait_for_signal(AudioManager._music_a.finished, 2.0)


func _make_animator() -> ModelAnimator:
	var model := Node3D.new()
	add_child_autofree(model)
	var animator := ModelAnimator.new()
	add_child_autofree(animator)
	animator.setup(model)
	animator.set_process(false)
	return animator
