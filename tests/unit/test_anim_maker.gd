extends GutTest
## The animation maker (tools/anim_maker/) and its first clip, the bow shot.

const _ClipMaker := preload("res://tools/anim_maker/clip_maker.gd")
const SKETCH := "res://tools/anim_maker/sketches/bow_shot.json"
const VEX := "res://assets/voxelgen/characters/hero_rogue.glb"
const STEP := 1.0 / 30.0

var _model: Node3D
var _player: PoseAnimPlayer


func before_each() -> void:
	_model = VoxelGenModel.instantiate(VEX)
	add_child_autofree(_model)
	PoseAnimPlayer.add_hand_attach(_model, "Left")
	_player = PoseAnimPlayer.new()
	add_child_autofree(_player)
	_player.bind(_model)
	_player.set_clip_data(PoseAnimPlayer.load_clip("bow_shot"))


func _at(part: String) -> Vector3:
	return (_model.find_child(part, true, false) as Node3D).global_position


func test_the_clip_is_the_one_of_its_sketch() -> void:
	var maker: RefCounted = _ClipMaker.new()
	var clip: Dictionary = maker.make(JSON.parse_string(FileAccess.get_file_as_string(SKETCH)), _model)
	var keys: Array = PoseAnimPlayer.load_clip("bow_shot")["keys"]
	assert_eq(clip["keys"].size(), keys.size())
	for i in [0, 20, 46, 75]:
		var made: Vector3 = PoseAnimPlayer._vec(clip["keys"][i]["root"])
		assert_lt(made.distance_to(PoseAnimPlayer._vec(keys[i]["root"])), 0.002, "make the clip again (picture %d)" % i)
	assert_lt(float(maker.report["LeftLeg too short (mm)"][0]), 1.0)
	assert_lt(float(maker.report["RightLeg too short (mm)"][0]), 1.0)


func test_the_feet_do_not_slide_while_shooting() -> void:
	_player.apply_at(0.8)
	var left: Vector3 = _at("LeftFoot")
	var right: Vector3 = _at("RightFoot")
	for i in range(30):
		_player.apply_at(0.8 + i * STEP)
		assert_lt(_at("LeftFoot").distance_to(left), 0.004)
		assert_lt(_at("RightFoot").distance_to(right), 0.004)


func test_the_draw_opens_the_arms() -> void:
	_player.apply_at(0.72)
	var nocked: float = _at("LeftHandAttach").distance_to(_at("RightHandAttach"))
	_player.apply_at(1.5)
	var drawn: float = _at("LeftHandAttach").distance_to(_at("RightHandAttach"))
	assert_almost_eq(nocked, 0.15, 0.03, "the fist is on the string")
	assert_almost_eq(drawn, 0.69, 0.03)
	assert_gt(_at("LeftHandAttach").z, 0.6, "the bow is in front")


func test_no_limb_jumps() -> void:
	var keys: Array = PoseAnimPlayer.load_clip("bow_shot")["keys"]
	for part: String in keys[0]["pose"]:
		for i in range(1, keys.size()):
			var turn: float = _player._key_quat(keys[i]["pose"][part]).angle_to(_player._key_quat(keys[i - 1]["pose"][part]))
			assert_lt(rad_to_deg(turn), 65.0, "%s at %.2f s" % [part, keys[i]["t"]])


func test_it_ends_as_it_starts() -> void:
	_player.apply_at(0.0)
	var start: Vector3 = _at("LeftHandAttach")
	_player.apply_at(2.5)
	assert_lt(_at("LeftHandAttach").distance_to(start), 0.03)


func test_the_string_follows_the_fist() -> void:
	for bow: String in ["bow", "longbow"]:
		var weapon: Node3D = HeroGear.make_weapon(bow)
		add_child_autofree(weapon)
		var string: BowString = BowString.add_to(weapon)
		assert_not_null(string, bow)
		var rest: Vector3 = string.get_notch()
		var fist: Vector3 = rest + Vector3(0.0, 0.02, -0.5)
		string.pull_to(fist)
		assert_almost_eq(string.get_notch().distance_to(fist), 0.0, 0.001)
		for i in range(2):
			var end: Vector3 = string._halves[i].global_transform * Vector3(0.0, -string._length if i == 0 else string._length, 0.0)
			assert_almost_eq(end.distance_to(fist), 0.0, 0.01, "both halves meet in the fist")
		string.release()
		string._process(2.0)
		assert_almost_eq(string.get_notch().distance_to(rest), 0.0, 0.001, "it comes back")


func test_other_weapons_have_no_string() -> void:
	var sword: Node3D = HeroGear.make_weapon("sword")
	add_child_autofree(sword)
	assert_null(BowString.add_to(sword))
