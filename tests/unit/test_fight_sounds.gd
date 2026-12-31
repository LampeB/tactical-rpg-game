extends GutTest
## The layers of a blow (docs/decisions/2026-12-31-layered-fight-sounds.md).

const ENEMY_DIR := "res://data/enemies/"
const HEROES: Array[String] = ["warrior", "mage", "rogue"]


func after_each() -> void:
	for player in AudioManager._blows._players:
		player.stop()


func _enemy(id: String) -> CombatEntity:
	return CombatEntity.from_enemy(load(ENEMY_DIR + id + ".tres"))


func _get_heard() -> Array[String]:
	var heard: Array[String] = []
	for player in AudioManager._blows._players:
		if player.playing:
			heard.append(player.stream.resource_path.get_file())
	return heard


func test_every_enemy_has_its_sounds() -> void:
	for file in DirAccess.get_files_at(ENEMY_DIR):
		var id: String = file.get_basename()
		if file.ends_with(".tres"):
			assert_true(FighterSounds.ENEMIES.has(id), id)


func test_every_recording_exists_and_ends_soon() -> void:
	var paths: Array[String] = []
	for swing in [BlowSounds.BLADE, BlowSounds.DAGGER, BlowSounds.HEAVY, BlowSounds.STAFF, BlowSounds.BODY]:
		for i in range(BlowSounds.LAYER_VERSIONS):
			paths.append(BlowSounds.layer_path("swing", swing, i))
	for edge in [BlowSounds.CUT, BlowSounds.CRUSH, BlowSounds.BITE]:
		for i in range(BlowSounds.LAYER_VERSIONS):
			paths.append(BlowSounds.layer_path("edge", edge, i))
	for target in [BlowSounds.FLESH, BlowSounds.METAL, BlowSounds.BONE, BlowSounds.WOOD,
			BlowSounds.SLIME, BlowSounds.SPIRIT]:
		for i in range(BlowSounds.LAYER_VERSIONS):
			paths.append(BlowSounds.layer_path("body", target, i))
	for voice in FighterSounds.ENEMIES.keys() + HEROES:
		paths.append_array(BlowSounds.voice_paths(StringName(voice)))
	for path in paths:
		assert_true(ResourceLoader.exists(path), path)
		if ResourceLoader.exists(path):
			assert_between((load(path) as AudioStream).get_length(), 0.1, 1.5, path)


func test_a_blow_lands_on_what_its_target_is_made_of() -> void:
	assert_eq(FighterSounds.made_of(_enemy("skeleton")), BlowSounds.BONE)
	assert_eq(FighterSounds.made_of(_enemy("slime")), BlowSounds.SLIME)
	assert_eq(FighterSounds.made_of(_enemy("goblin")), BlowSounds.FLESH)


func test_a_guard_rings() -> void:
	var goblin: CombatEntity = _enemy("goblin")
	goblin.is_defending = true
	assert_eq(FighterSounds.made_of(goblin), BlowSounds.METAL)


func test_a_blow_plays_its_two_layers_then_the_voice() -> void:
	var goblin: CombatEntity = _enemy("goblin")
	AudioManager.play_blow(_enemy("minotaur"), null, goblin)
	AudioManager.play_voice(goblin)
	var heard: Array[String] = _get_heard()
	assert_eq(heard.size(), 2, str(heard))
	assert_true(heard.any(func(file: String) -> bool: return file.begins_with("edge_crush")))
	assert_true(heard.any(func(file: String) -> bool: return file.begins_with("body_flesh")))
	await wait_seconds(BlowSounds.VOICE_DELAY_MAX + 0.05)
	assert_true(_get_heard().any(func(file: String) -> bool: return file.begins_with("goblin_hurt")))


func test_a_swing_is_loudest_just_before_the_blow() -> void:
	var lead: float = 0.45
	AudioManager.play_swing(_enemy("bandit"), null, lead)
	assert_eq(_get_heard().size(), 0, "too early")
	await wait_seconds(lead - BlowSounds.SWING_PEAK)
	assert_eq(_get_heard().size(), 1)


func test_two_blows_in_a_row_differ() -> void:
	var blows: BlowSounds = AudioManager._blows
	for i in range(12):
		var first: String = blows._pick("body", BlowSounds.FLESH)
		assert_ne(blows._pick("body", BlowSounds.FLESH), first)


func test_the_layers_never_saturate() -> void:
	assert_true(AudioServer.get_bus_effect(0, 0) is AudioEffectHardLimiter)
