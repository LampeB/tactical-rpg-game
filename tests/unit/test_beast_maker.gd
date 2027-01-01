extends GutTest
## The beasts of the animation maker (tools/anim_maker/beast_maker.gd) and their clips.

const _BeastMaker := preload("res://tools/anim_maker/beast_maker.gd")
const SKETCH := "res://tools/anim_maker/sketches/%s.json"
const CLIPS: Dictionary = {
	"wolf": ["quadruped_idle", "quadruped_walk", "quadruped_run", "quadruped_bite", "quadruped_hurt", "quadruped_death"],
	"bat": ["bat_idle", "bat_run", "bat_bite", "bat_hurt", "bat_death"],
	"spider": ["spider_idle", "spider_walk", "spider_run", "spider_bite", "spider_hurt", "spider_death"],
	"slime": ["slime_idle", "slime_run", "slime_bite", "slime_hurt", "slime_death"],
}
const STEP := 1.0 / 30.0

var _model: Node3D
var _player: PoseAnimPlayer


func _take(beast: String) -> void:
	_model = VoxelGenModel.instantiate("res://assets/voxelgen/enemies/%s.glb" % beast)
	add_child_autofree(_model)
	_player = PoseAnimPlayer.new()
	add_child_autofree(_player)
	_player.bind(_model)


## Some points of each mesh, in its axes: a box would reach further than a thin leg held askew.
func _get_points() -> Dictionary:
	var points: Dictionary = {}
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		var some := PackedVector3Array()
		for surface in range(mesh.mesh.get_surface_count()):
			var all: PackedVector3Array = mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for i in range(0, all.size(), 13):
				some.append(all[i])
		points[mesh] = some
	return points


func test_the_clips_are_the_ones_of_their_sketches() -> void:
	for beast: String in CLIPS:
		for clip_name: String in [CLIPS[beast][0], CLIPS[beast][-2]]:
			_take(beast)
			var made: Dictionary = _BeastMaker.new().make(
				JSON.parse_string(FileAccess.get_file_as_string(SKETCH % clip_name)), _model)
			var keys: Array = PoseAnimPlayer.load_clip(clip_name)["keys"]
			assert_eq(made["keys"].size(), keys.size(), clip_name)
			var off := 0.0
			for i in range(keys.size()):
				for part: String in made["keys"][i]["pose"]:
					var now: Vector3 = PoseAnimPlayer._vec(made["keys"][i]["pose"][part])
					off = maxf(off, (now - PoseAnimPlayer._vec(keys[i]["pose"].get(part))).length())
			assert_lt(off, 1.0, "%s: make it again from its sketch" % clip_name)


func test_a_clip_that_loops_ends_as_it_starts() -> void:
	for beast: String in CLIPS:
		for clip_name: String in CLIPS[beast]:
			var clip: Dictionary = PoseAnimPlayer.load_clip(clip_name)
			if not clip.get("loop", false):
				continue
			var first: Dictionary = clip["keys"][0]
			var last: Dictionary = clip["keys"][-1]
			assert_eq(first["pose"], last["pose"], clip_name)
			assert_eq(first.get("root"), last.get("root"), clip_name)


func test_nothing_sinks_into_the_ground() -> void:
	for beast: String in CLIPS:
		_take(beast)
		var points: Dictionary = _get_points()
		for clip_name: String in CLIPS[beast]:
			_player.set_clip_data(PoseAnimPlayer.load_clip(clip_name))
			var deepest := 0.0
			var where := ""
			for i in range(int(_player.get_length() / STEP / 2.0) + 1):
				_player.apply_at(i * STEP * 2.0)
				for mesh: MeshInstance3D in points:
					var low: float = INF
					for point: Vector3 in mesh.global_transform * (points[mesh] as PackedVector3Array):
						low = minf(low, point.y)
					if low < deepest:
						deepest = low
						where = "%s at %.2f s" % [mesh.name, i * STEP * 2.0]
			assert_gt(deepest, -0.04, "%s: %s" % [clip_name, where])


## On the ground a foot goes back at a steady speed: it does not slip under a body that advances.
func test_a_foot_on_the_ground_does_not_slip() -> void:
	for row: Array in [["wolf", "quadruped_walk", "BackLeft"], ["wolf", "quadruped_walk", "FrontRight"],
			["spider", "spider_walk", "Left2"], ["spider", "spider_run", "Right4"]]:
		_take(row[0])
		var sketch: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SKETCH % row[1]))
		var gait: Dictionary = sketch["gait"]
		var name: String = row[2]
		var part: Node3D = _model.find_child(name + "Foot", true, false)
		if part == null:
			part = _model.find_child(name.left(-1) + "Shin" + name.right(1), true, false)
		var sole: Vector3 = part.to_local(_BeastMaker._get_sole(part))
		_player.set_clip_data(PoseAnimPlayer.load_clip(row[1]))
		var length: float = _player.get_length()
		var late: float = gait["late"].get(name, 0.0)
		var speed: float = float(gait["stride"]) / (float(gait["duty"]) * length)
		for share: float in [0.3, 0.5, 0.7]:
			var t: float = fposmod(late + float(gait["duty"]) * share, 1.0) * length
			_player.apply_at(t - 0.01)
			var before: Vector3 = part.to_global(sole)
			_player.apply_at(t + 0.01)
			var after: Vector3 = part.to_global(sole)
			assert_almost_eq((before.z - after.z) / 0.02, speed, speed * 0.25, "%s %s" % [row[1], name])
			assert_almost_eq(after.y, 0.0, 0.03, "%s %s" % [row[1], name])


func test_the_dead_lie_on_the_ground() -> void:
	for beast: String in CLIPS:
		_take(beast)
		var clip: Dictionary = PoseAnimPlayer.load_clip(CLIPS[beast][-1])
		assert_true(clip["hold"], beast)
		_player.set_clip_data(clip)
		_player.apply_at(_player.get_length())
		var body: Basis = (_model.find_child("Body", true, false) as Node3D).global_basis
		if beast == "slime":
			assert_lt(body.y.length(), 0.15, "a puddle")
		else:
			assert_lt(body.y.y, 0.2, "%s is on its back or its side" % beast)
