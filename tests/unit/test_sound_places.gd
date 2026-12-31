extends GutTest
## Things heard where they stand, the sounds of a room, and the steps on a rug
## (docs/decisions/2026-12-31-layered-fight-sounds.md).

const _RoomScene := preload("res://scenes/dungeon_world/room_instance.tscn")


func after_each() -> void:
	AudioManager.leave_places()
	AudioManager.stop_music(0.01)


func test_every_spot_loops() -> void:
	for kind: String in SoundSpot.KINDS:
		var spot: SoundSpot = autofree(SoundSpot.make(kind))
		assert_true((spot.stream as AudioStreamOggVorbis).loop, kind)
		assert_eq(spot.bus, &"Ambient", kind)


func test_a_spot_plays_again_when_its_scene_comes_back() -> void:
	var spot: SoundSpot = SoundSpot.make("fountain")
	add_child_autofree(spot)
	await wait_physics_frames(2)
	assert_true(spot.playing)
	remove_child(spot)
	assert_false(spot.playing)
	add_child(spot)
	await wait_physics_frames(2)
	assert_true(spot.playing)


func test_each_room_theme_has_its_sounds() -> void:
	for theme: String in RoomDressing.THEMES:
		assert_true(AudioManager.SURROUNDINGS.has(theme), theme)
	for key: String in AudioManager.SURROUNDINGS:
		var sounds: Array = AudioManager.SURROUNDINGS[key]
		for i in range(sounds.size()):
			assert_true(ResourceLoader.exists(AudioManager._DETAIL % sounds[i]), sounds[i])


func test_surroundings_stay_with_the_place() -> void:
	AudioManager.enter_place("dungeon")
	AudioManager.set_surroundings("crypt")
	AudioManager.enter_place("dungeon")  # back from a screen
	assert_eq(AudioManager._surroundings, "crypt")
	assert_eq(AudioManager._ambience._details.size(),
		AudioManager.AMBIENT_DETAILS["dungeon"].size() + AudioManager.SURROUNDINGS["crypt"].size())
	AudioManager.enter_place("town")
	assert_eq(AudioManager._surroundings, "")


func test_the_rug_muffles_the_steps() -> void:
	var data := RoomData.new()
	data.id = "library"
	data.room_type = Enums.RoomType.EVENT
	var room: Node3D = _RoomScene.instantiate()
	add_child_autofree(room)
	room.position = Vector3(32.0, 0.0, 16.0)
	room.setup(data)
	assert_eq(room.floor_kind_at(room.global_position), Footsteps.RUG)
	assert_eq(room.floor_kind_at(room.global_position + Vector3(5.0, 0.0, 5.0)), Footsteps.STONE)


func test_a_crypt_is_bare_stone() -> void:
	var data := RoomData.new()
	data.id = "tomb"
	data.room_type = Enums.RoomType.SHRINE
	var room: Node3D = _RoomScene.instantiate()
	add_child_autofree(room)
	room.setup(data)
	assert_eq(room.floor_kind_at(room.global_position), Footsteps.STONE)


func test_a_hidden_room_is_silent() -> void:
	var room: Node3D = Node3D.new()
	room.visible = false
	room.add_child(SoundSpot.make("campfire"))
	add_child_autofree(room)
	await wait_physics_frames(2)
	var spot: SoundSpot = room.get_child(0)
	assert_false(spot.playing)
	room.visible = true
	await wait_physics_frames(2)
	assert_true(spot.playing)
	room.visible = false
	assert_false(spot.playing)


func test_the_campfire_of_a_room_is_heard() -> void:
	var data := RoomData.new()
	data.id = "camp"
	data.room_type = Enums.RoomType.NPC
	var room: Node3D = _RoomScene.instantiate()
	add_child_autofree(room)
	room.setup(data)
	assert_eq(room.find_children("*", "AudioStreamPlayer3D", true, false).size(), 1)
