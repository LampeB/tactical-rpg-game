extends GutTest
## Music from the end of a fight to the way back (docs/loot-and-economy.md).


func before_each() -> void:
	AudioManager.play_music("overworld")


func after_each() -> void:
	AudioManager._is_fight_won = false
	AudioManager.stop_music(0.01)
	await wait_seconds(0.05)


func _win_a_fight() -> void:
	AudioManager._music_before_battle = "overworld"
	EventBus.combat_ended.emit(true, [])


func test_the_loot_of_a_fight_is_silent() -> void:
	_win_a_fight()
	assert_eq(AudioManager._current_music_key, "victory")
	EventBus.loot_screen_shown.emit()
	assert_eq(AudioManager._current_music_key, "")
	await wait_seconds(0.7)
	assert_false(AudioManager._music_a.playing)


func test_the_music_comes_back_after_the_loot() -> void:
	_win_a_fight()
	EventBus.loot_screen_shown.emit()
	EventBus.loot_screen_closed.emit()
	assert_eq(AudioManager._current_music_key, "overworld")
	await wait_seconds(0.7)
	assert_true(AudioManager._music_a.playing)


func test_a_chest_keeps_the_music() -> void:
	EventBus.loot_screen_shown.emit()
	assert_eq(AudioManager._current_music_key, "overworld")
	EventBus.loot_screen_closed.emit()
	assert_eq(AudioManager._current_music_key, "overworld")
