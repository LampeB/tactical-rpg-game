extends GutTest
## The animation maker (tools/anim_maker/) and its first clip, the bow shot.

const _ClipMaker := preload("res://tools/anim_maker/clip_maker.gd")
const _BodyCheck := preload("res://tools/anim_maker/body_check.gd")
const SKETCH := "res://tools/anim_maker/sketches/bow_shot.json"
const VEX := "res://assets/voxelgen/characters/hero_rogue.glb"
const STEP := 1.0 / 30.0

var _model: Node3D
var _world: Node3D  ## Where the arrow flies.
var _player: PoseAnimPlayer


func before_each() -> void:
	_model = VoxelGenModel.instantiate(VEX)
	add_child_autofree(_model)
	_world = Node3D.new()
	add_child_autofree(_world)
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
	assert_eq(clip["length"], _player.get_length())
	for event: String in clip["events"]:
		assert_almost_eq(float(clip["events"][event]), float(_player._clip["events"][event]), 0.0001, event)
	var root_off: float = 0.0
	var turn_off: float = 0.0
	for i in range(keys.size()):
		root_off = maxf(root_off, PoseAnimPlayer._vec(clip["keys"][i]["root"]).distance_to(PoseAnimPlayer._vec(keys[i]["root"])))
		for part: String in keys[i]["pose"]:
			turn_off = maxf(turn_off, _player._key_quat(clip["keys"][i]["pose"][part]).angle_to(_player._key_quat(keys[i]["pose"][part])))
	assert_lt(root_off, 0.002, "make the clip again")
	assert_lt(rad_to_deg(turn_off), 0.5, "make the clip again")
	# less than half a voxel
	assert_lt(float(maker.report["LeftLeg too short (mm)"][0]), 3.0)
	assert_lt(float(maker.report["RightLeg too short (mm)"][0]), 1.0)
	for arm: String in ["LeftArm", "RightArm"]:
		assert_lt(float(maker.report.get(arm + " too short (mm)", [0.0])[0]), 25.0, arm)
	assert_lt(float(maker.report["weight off the feet (mm)"][0]), 80.0)


func test_a_kick_at_the_release_is_felt_on_any_picture() -> void:
	var made: Array[Array] = []
	for kicked: bool in [true, false]:
		# a release at 2.3 s falls right on a picture
		var text: String = FileAccess.get_file_as_string(SKETCH).replace("\"release\": 2.2", "\"release\": 2.3").replace("\"t\": 2.2,", "\"t\": 2.3,")
		var sketch: Dictionary = JSON.parse_string(text)
		if not kicked:
			(sketch["kicks"][0] as Dictionary).erase("RightFist")
		made.append((_ClipMaker.new() as RefCounted).make(sketch, _model)["keys"])
	var turn: float = 0.0
	for i in range(69, 73):
		turn = maxf(turn, _player._key_quat(made[0][i]["pose"]["RightForearm"]).angle_to(_player._key_quat(made[1][i]["pose"]["RightForearm"])))
	assert_gt(rad_to_deg(turn), 1.0)


func test_the_feet_do_not_slide_while_shooting() -> void:
	_player.apply_at(1.25)
	var left: Vector3 = _at("LeftFoot")
	var right: Vector3 = _at("RightFoot")
	for i in range(28):
		_player.apply_at(1.25 + i * STEP)
		assert_lt(_at("LeftFoot").distance_to(left), 0.004)
		assert_lt(_at("RightFoot").distance_to(right), 0.004)


func test_the_draw_opens_the_arms() -> void:
	var hook: Node3D = StringHand.add_marker(_model)
	_player.apply_at(1.2)
	var nocked: float = _at("LeftHandAttach").distance_to(hook.global_position)
	_player.apply_at(2.15)
	var drawn: float = _at("LeftHandAttach").distance_to(hook.global_position)
	assert_almost_eq(nocked, 0.18, 0.03, "the fingers are on the string")
	assert_almost_eq(drawn, 0.66, 0.03)
	_player.apply_at(2.1833)
	assert_gt(_at("LeftHandAttach").distance_to(hook.global_position), drawn - 0.005, "it does not let go before the release")
	assert_gt(_at("LeftHandAttach").z, 0.6, "the bow is in front")


func test_nothing_goes_through_the_body() -> void:
	var shot: BowShot = BowShot.make(_model, _world, PoseAnimPlayer.load_clip("bow_shot"))
	var check: RefCounted = _BodyCheck.new(_model)
	for i in range(202):
		var time: float = minf(i * STEP * 0.5, 3.35)
		_player.apply_at(time)
		shot.place(time)
		if time > 2.2:
			shot.string._process(STEP * 0.5)  # it turns back with time
		var in_hand: bool = time >= 0.5 and time <= 2.2
		var contacts: Array = check.find(shot.string, _BodyCheck.get_arrow(shot.arrow.global_position, shot.arrow.global_basis.y) if in_hand else PackedVector3Array())
		for j in range(contacts.size()):
			# the arm that reaches across lies on the chest
			var most: float = 0.035 if contacts[j].line == "RightArm" and contacts[j].part == "Chest" else 0.006
			assert_lt(contacts[j].depth, most, "%s in %s at %.2f s" % [contacts[j].line, contacts[j].part, time])


func test_the_check_sees_a_hand_in_the_head() -> void:
	var clip: Dictionary = {"length": 1.0, "keys": [{"t": 0.0, "pose": {"RightArm": [-90, 0, 0], "RightForearm": [-140, 40, 0]}}, {"t": 1.0, "pose": {}}]}
	_player.set_clip_data(clip)
	_player.apply_at(0.0)
	var contacts: Array = _BodyCheck.new(_model).find(null)
	assert_true(contacts.any(func(c: RefCounted) -> bool: return c.line == "RightHand" and c.part == "Head"))
	for i in range(contacts.size()):
		assert_almost_eq((contacts[i].out as Vector3).length(), 1.0, 0.01)


func test_the_check_sees_the_string_and_the_arrow_in_the_head() -> void:
	var shot: BowShot = BowShot.make(_model, _world, PoseAnimPlayer.load_clip("bow_shot"))
	_player.apply_at(1.95)
	var head: Vector3 = _at("Head") + Vector3(0, 0.1, 0)
	shot.string.pull_to(head)
	var contacts: Array = _BodyCheck.new(_model).find(shot.string, _BodyCheck.get_arrow(head, Vector3.BACK))
	for line: String in ["string", "arrow"]:
		assert_true(contacts.any(func(c: RefCounted) -> bool: return c.line == line and c.part == "Head" and c.depth > 0.05), line)


func test_every_hero_has_the_string_hand_hidden() -> void:
	for hero: String in ["warrior", "mage", "rogue"]:
		var model: Node3D = autofree(VoxelGenModel.instantiate("res://assets/voxelgen/characters/hero_%s.glb" % hero))
		var hook: Node3D = model.find_child("hook_r", true, false) as Node3D
		assert_not_null(hook, hero)
		assert_false(hook.visible, hero)


func test_no_shot_without_its_events_or_a_string() -> void:
	var clip: Dictionary = PoseAnimPlayer.load_clip("bow_shot")
	var hand: Node3D = _model.find_child("LeftHandAttach", true, false)
	assert_null(BowShot.make(_model, _world, {"events": {"grab": 0.5}}))
	assert_null(BowShot.make(_model, _world, clip, "sword"))
	assert_eq(hand.get_child_count() + _world.get_child_count(), 0)


func test_the_arrow_lies_beside_the_bow_and_over_the_hand() -> void:
	var shot: BowShot = BowShot.make(_model, _world, PoseAnimPlayer.load_clip("bow_shot"))
	_player.apply_at(1.95)
	shot.place(1.95)
	var way: Vector3 = shot.arrow.global_basis.y.normalized()
	var grip: Vector3 = _at("LeftHandAttach")
	var near: Vector3 = Geometry3D.get_closest_point_to_segment_uncapped(grip, shot.arrow.global_position, shot.arrow.global_position + way)
	assert_gt(near.y - grip.y, 0.07, "over the hand")
	assert_gt(absf(near.x - grip.x), 0.015, "beside the stave")
	assert_lt(way.angle_to(Vector3.BACK), deg_to_rad(5.0))
	var stave: Vector3 = shot.string.get_tips()[0] - shot.string.get_tips()[1]
	assert_lt(rad_to_deg(stave.angle_to(Vector3.UP)), 5.0, "the bow is upright")


func test_the_arrow_comes_from_the_quiver_and_falls_on_its_way() -> void:
	var shot: BowShot = BowShot.make(_model, _world, PoseAnimPlayer.load_clip("bow_shot"))
	var at: Array[Vector3] = []
	var way: Array[Vector3] = []
	for time: float in [0.5, 2.2, 2.4, 2.6]:
		_player.apply_at(time)
		shot.place(time)
		assert_true(shot.arrow.visible)
		at.append(shot.arrow.global_position)
		way.append(shot.arrow.global_basis.y.normalized())
	assert_lt(at[0].distance_to(shot._quiver.global_position), 0.45, "in the quiver")
	assert_lt(way[0].y, -0.8, "its point is down there")
	assert_gt(at[2].z, at[1].z + 4.0)
	assert_gt(at[3].z, at[2].z + 4.0)
	assert_lt(at[3].y - at[2].y, at[2].y - at[1].y - 0.2, "it falls faster and faster")
	assert_lt(way[3].y, way[1].y - 0.1, "its point goes down")
	shot.place(3.35)
	assert_false(shot.arrow.visible)


func test_the_arrow_leaves_the_quiver_by_its_mouth() -> void:
	var shot: BowShot = BowShot.make(_model, _world, PoseAnimPlayer.load_clip("bow_shot"))
	var out_at: float = 0.0
	for i in range(80):
		var time: float = 0.5 + i / 120.0
		_player.apply_at(time)
		shot.place(time)
		var arrow: PackedVector3Array = _BodyCheck.get_arrow(shot.arrow.global_position, shot.arrow.global_basis.y)
		var mouth: Vector3 = shot._quiver.global_transform * BowShot.MOUTH
		if out_at == 0.0 and arrow[0].distance_to(mouth) > _BodyCheck.ARROW:
			out_at = time
		if out_at == 0.0:
			assert_lt(Geometry3D.get_closest_point_to_segment(mouth, arrow[0], arrow[1]).distance_to(mouth), 0.03, "%.2f s" % time)
	assert_between(out_at, 0.6, 0.85, "it is pulled right out")


func test_a_shot_leaves_nothing_behind() -> void:
	var hand: Node3D = _model.find_child("LeftHandAttach", true, false)
	var shot: BowShot = BowShot.make(_model, _world, PoseAnimPlayer.load_clip("bow_shot"))
	shot.place(1.65)
	shot.clear()
	shot.clear()
	assert_eq(hand.get_child_count() + _world.get_child_count(), 0)
	assert_null(_model.find_child("Quiver", true, false))
	assert_false((_model.find_child("hook_r", true, false) as Node3D).visible)


func test_the_tools_load() -> void:
	for tool: String in ["anim_preview/anim_preview", "anim_maker/anim_maker"]:
		assert_true((load("res://tools/%s.gd" % tool) as GDScript).can_instantiate(), tool)


func test_two_fingers_hold_the_string() -> void:
	var fist: MeshInstance3D = _model.find_child("RightHand", true, false)
	var hook: MeshInstance3D = _model.find_child("hook_r", true, false)
	assert_false(hook.visible)
	var layers: int = fist.layers
	var shot: BowShot = BowShot.make(_model, _world, PoseAnimPlayer.load_clip("bow_shot"))
	shot.place(1.65)
	assert_true(hook.visible)
	assert_eq(fist.layers, 0, "no camera sees the fist")
	shot.place(3.1)
	assert_false(hook.visible)
	assert_eq(fist.layers, layers)
	assert_is(fist.get_active_material(0), ShaderMaterial, "it keeps its surface")


func test_no_limb_jumps() -> void:
	var keys: Array = PoseAnimPlayer.load_clip("bow_shot")["keys"]
	for part: String in keys[0]["pose"]:
		for i in range(1, keys.size()):
			var turn: float = _player._key_quat(keys[i]["pose"][part]).angle_to(_player._key_quat(keys[i - 1]["pose"][part]))
			var time: float = keys[i]["t"]
			var most: float = 40.0
			assert_lt(rad_to_deg(turn), most, "%s at %.2f s" % [part, time])


func test_it_ends_as_it_starts() -> void:
	_player.apply_at(0.0)
	var start: Vector3 = _at("LeftHandAttach")
	_player.apply_at(3.35)
	assert_lt(_at("LeftHandAttach").distance_to(start), 0.03)


func test_the_string_follows_the_fist() -> void:
	for bow: String in ["bow", "longbow"]:
		var weapon: Node3D = HeroGear.make_weapon(bow)
		_world.add_child(weapon)
		var string: BowString = BowString.add_to(weapon)
		assert_not_null(string, bow)
		assert_false(string.is_processing(), "nobody has touched it")
		var held: float = string.get_notch().distance_to(weapon.global_position)
		var fist: Vector3 = weapon.global_position + Vector3(0.1, 0.08, -0.6)
		string.pull_to(fist)
		assert_almost_eq(string.get_notch().distance_to(fist), 0.0, 0.001)
		for i in range(2):
			var end: Vector3 = string._halves[i].global_transform * Vector3(0.0, -string._length if i == 0 else string._length, 0.0)
			assert_almost_eq(end.distance_to(fist), 0.0, 0.01, "both halves meet in the fingers")
		assert_lt(string._limbs[0].rotation.x, -0.1, "the limbs bend")
		assert_gt(string._limbs[1].rotation.x, 0.1, "the limbs bend")
		string.release()
		assert_almost_eq(string.get_notch().distance_to(weapon.global_position), held, 0.001, "the arrow has left")
		assert_true(string.is_processing())
		string._process(0.04)
		assert_gt(absf(string.get_notch().distance_to(weapon.global_position) - held), 0.005, "it hums")
		string._process(2.0)
		assert_almost_eq(string.get_notch().distance_to(weapon.global_position), held, 0.001, "it comes back")


func test_other_weapons_have_no_string() -> void:
	var sword: Node3D = HeroGear.make_weapon("sword")
	add_child_autofree(sword)
	assert_null(BowString.add_to(sword))
