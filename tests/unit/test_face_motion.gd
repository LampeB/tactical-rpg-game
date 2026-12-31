extends GutTest
## The living face (FaceMotion): one drawing of each kind at a time, whatever happens.

const FACES: Array[String] = [
	"res://assets/voxelgen/characters/hero_warrior.glb",
	"res://assets/voxelgen/characters/hero_mage.glb",
	"res://assets/voxelgen/characters/hero_rogue.glb",
	"res://assets/voxelgen/village/keeper_merchant.glb",
	"res://assets/voxelgen/village/keeper_smith.glb",
	"res://assets/voxelgen/village/keeper_weaver.glb",
	"res://assets/voxelgen/village/keeper_doctor.glb",
]


func _face(path: String = FACES[2]) -> FaceMotion:
	var model: Node3D = VoxelGenModel.instantiate(path)
	add_child_autofree(model)
	var face: FaceMotion = FaceMotion.of(model)
	# the test gives the time, and says when it blinks and looks aside
	face.set_process(false)
	face._next_blink = 1000.0
	face._next_glance = 1000.0
	return face


## The drawings shown: eyes, brow, mouth.
func _get_shown(face: FaceMotion) -> Array[String]:
	var shown: Array[String] = []
	for kind: String in face._drawings:
		for drawing: String in face._drawings[kind]:
			if face._drawings[kind][drawing].visible:
				shown.append(drawing)
	return shown


func test_every_face_has_every_drawing_it_may_show() -> void:
	for path in FACES:
		var face: FaceMotion = _face(path)
		assert_eq(_get_shown(face), ["open_1", "rest", "rest"] as Array[String], path)
		for mood: FaceMotion.Mood in FaceMotion.Mood.values():
			for gaze in range(3):
				face._gaze = gaze
				face.feel(mood, 1.0)
				assert_eq(_get_shown(face).size(), 3, "%s, mood %d, gaze %d" % [path, mood, gaze])
		for mouth in FaceMotion._SPEECH:
			assert_true(face._drawings["mouth"].has(mouth), "%s says %s" % [path, mouth])


func test_a_mood_passes() -> void:
	var face: FaceMotion = _face()
	face.feel(FaceMotion.Mood.HAPPY, 0.5)
	assert_eq(_get_shown(face), ["open_1", "up", "smile"] as Array[String])
	face._process(0.6)
	assert_eq(_get_shown(face), ["open_1", "rest", "rest"] as Array[String])


func test_it_blinks() -> void:
	var face: FaceMotion = _face()
	face._next_blink = 0.1
	face._process(0.12)
	assert_eq(_get_shown(face)[0], "half_1")
	face._process(0.06)
	assert_eq(_get_shown(face)[0], "closed_1")
	face._process(0.2)
	assert_eq(_get_shown(face)[0], "open_1")
	assert_gt(face._next_blink, face._clock)


func test_the_mouth_moves_while_it_speaks() -> void:
	var face: FaceMotion = _face()
	face.speak(1.0)
	var mouths: Dictionary = {}
	for i in range(30):
		face._process(1.0 / 60.0)
		mouths[_get_shown(face)[2]] = true
	assert_gt(mouths.size(), 2)
	face._process(1.0)
	assert_eq(_get_shown(face)[2], "rest")


func test_the_face_follows_the_fight() -> void:
	var face: FaceMotion = _face()
	face.follow_clip("attack_slash", 0.5)
	assert_eq(_get_shown(face)[1], "angry")
	face.follow_clip("hurt", 0.5)
	assert_eq(_get_shown(face), ["closed_1", "angry", "open"] as Array[String])
	face.follow_clip("cast", 1.0)
	face.follow_clip("death", 1.0)
	face._process(0.1)
	assert_eq(_get_shown(face)[2], "rest", "a spell cut short: the mouth stops")
	face._process(5.0)
	assert_eq(_get_shown(face)[0], "closed_1", "the fallen keep their eyes closed")
	face.follow_clip("idle", 1.0)
	face._process(0.1)
	assert_eq(_get_shown(face)[0], "open_1", "and open them when they rise")


func test_a_clip_of_the_body_changes_the_face() -> void:
	var face: FaceMotion = _face()
	var player := PoseAnimPlayer.new()
	face.get_parent().add_child(player)
	player.bind(face.get_parent())
	player.play("hurt")
	assert_eq(_get_shown(face), ["closed_1", "angry", "open"] as Array[String])


func test_the_moods_name_real_clips() -> void:
	for clip: String in FaceMotion._CLIP_MOODS.keys() + ["death", "cast"]:
		assert_true(FileAccess.file_exists("res://data/animations/%s.json" % clip), clip)


func test_a_model_without_a_face_gets_none() -> void:
	var bare := Node3D.new()
	add_child_autofree(bare)
	assert_null(FaceMotion.add_to(bare))
	assert_null(FaceMotion.of(bare))
	assert_null(FaceMotion.of(null))
