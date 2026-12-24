extends SceneTree
## Converts clips of the Universal Animation Library (Quaternius, CC0) to the pose clips
## of the game (data/animations/*.json, docs/animation_format.md).
##
## Run (from the project root), with the folder that holds UAL1_Standard.fbx and
## UAL2_Standard.fbx:
##   godot --headless --path . -s res://tools/convert_animations.gd -- --library=<folder> [--only=run,cast]

const OUT_DIR := "res://data/animations/"
const RATE := 30.0  ## Keys per second
const REST_TIME := 0.2  ## Seconds from the last pose of a clip back to the rest pose

## Game clip -> library file, its clips played one after the other, and the clip options.
## "cut": seconds kept, when the library clip ends on a long still pose.
const CLIPS: Dictionary[String, Dictionary] = {
	"run": {"file": "UAL1_Standard", "from": ["Sprint_Loop"], "loop": true},
	"stance_melee": {"file": "UAL1_Standard", "from": ["Sword_Idle"], "loop": true},
	"stance_spell": {"file": "UAL1_Standard", "from": ["Spell_Simple_Idle_Loop"], "loop": true},
	"stance_guard": {"file": "UAL2_Standard", "from": ["Idle_Shield_Loop"], "loop": true},
	"attack_slash": {"file": "UAL2_Standard", "from": ["Sword_Regular_A", "Sword_Regular_A_Rec"],
		"cut": 1.05, "events": {"hit": 0.25}},
	"attack_slash_back": {"file": "UAL2_Standard", "from": ["Sword_Regular_B", "Sword_Regular_B_Rec"],
		"cut": 1.3, "events": {"hit": 0.25}},
	"attack_heavy": {"file": "UAL1_Standard", "from": ["Sword_Attack"], "cut": 1.2, "events": {"hit": 0.43}},
	"cast": {"file": "UAL1_Standard", "from": ["Spell_Simple_Enter", "Spell_Simple_Shoot", "Spell_Simple_Exit"],
		"events": {"release": 0.6}},
	"defend": {"file": "UAL2_Standard", "from": ["Sword_Block"], "cut": 1.0},
	"hurt": {"file": "UAL1_Standard", "from": ["Hit_Chest"]},
	"death": {"file": "UAL1_Standard", "from": ["Death01"], "hold": true},
	"stand_up": {"file": "UAL2_Standard", "from": ["LayToIdle"]},
}

## Part of the game -> bone of the library, parent part. Parents come first.
const BONES: Dictionary[String, Array] = {
	"Hip": ["pelvis", ""], "Chest": ["spine_03", "Hip"], "Neck": ["neck_01", "Chest"], "Head": ["Head", "Neck"],
	"LeftArm": ["upperarm_l", "Chest"], "LeftForearm": ["lowerarm_l", "LeftArm"], "LeftHand": ["hand_l", "LeftForearm"],
	"RightArm": ["upperarm_r", "Chest"], "RightForearm": ["lowerarm_r", "RightArm"], "RightHand": ["hand_r", "RightForearm"],
	"LeftThigh": ["thigh_l", "Hip"], "LeftLeg": ["calf_l", "LeftThigh"], "LeftFoot": ["foot_l", "LeftLeg"],
	"RightThigh": ["thigh_r", "Hip"], "RightLeg": ["calf_r", "RightThigh"], "RightFoot": ["foot_r", "RightLeg"],
}

## The library is Z up, facing -Y; the game is Y up, facing +Z.
var _to_game := Quaternion(Vector3.RIGHT, -PI / 2.0)
var _skeletons: Dictionary[String, Skeleton3D] = {}
var _players: Dictionary[String, AnimationPlayer] = {}


func _init() -> void:
	_convert.call_deferred()  # poses are only computed inside the tree


func _convert() -> void:
	var library := ""
	var only := PackedStringArray()
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--library="):
			library = argument.trim_prefix("--library=")
		elif argument.begins_with("--only="):
			only = argument.trim_prefix("--only=").split(",")
	for clip_name in only:
		if not CLIPS.has(clip_name):
			push_error("Unknown clip %s" % clip_name)
			quit(1)
			return
	for clip_name in CLIPS:
		if not only.is_empty() and not clip_name in only:
			continue
		var options: Dictionary = CLIPS[clip_name]
		var file: String = options["file"]
		if not _skeletons.has(file) and not _open(library.path_join(file + ".fbx"), file):
			quit(1)
			return
		if not _write(clip_name, options):
			quit(1)
			return
	quit()


func _open(path: String, file: String) -> bool:
	var document := FBXDocument.new()
	var state := FBXState.new()
	if document.append_from_file(path, state) != OK:
		push_error("Cannot read %s" % path)
		return false
	var scene: Node = document.generate_scene(state)
	root.add_child(scene)
	_skeletons[file] = scene.find_children("*", "Skeleton3D", true, false)[0]
	_players[file] = scene.find_children("*", "AnimationPlayer", true, false)[0]
	return true


func _write(clip_name: String, options: Dictionary) -> bool:
	var skeleton: Skeleton3D = _skeletons[options["file"]]
	var keys: Array[Dictionary] = []
	var start := 0.0
	var sources: Array = options["from"]
	for i in range(sources.size()):
		var animation: Animation = _players[options["file"]].get_animation("Armature|%s" % sources[i])
		if animation == null:
			push_error("%s: no clip %s in the library" % [clip_name, sources[i]])
			return false
		var steps: int = roundi(animation.length * RATE)
		for step in range(0 if keys.is_empty() else 1, steps + 1):
			var time: float = animation.length * step / steps
			if start + time > float(options.get("cut", INF)):
				break
			_pose(skeleton, animation, time)
			keys.append(_key(skeleton, start + time))
		start = minf(start + animation.length, options.get("cut", INF))
	if not options.has("loop") and not options.has("hold"):
		start += REST_TIME
		keys.append({"t": snappedf(start, 0.001), "pose": {}})
	var clip: Dictionary = {
		"name": clip_name,
		"source": "Universal Animation Library, Quaternius, CC0: %s" % ", ".join(options["from"]),
		"length": snappedf(start, 0.001),
		"hip_height": snappedf(_hip_rest(skeleton).y, 0.001),
	}
	for option in PackedStringArray(["loop", "hold", "events"]):
		if options.has(option):
			clip[option] = options[option]
	var lines := PackedStringArray()
	for key in keys:
		lines.append(JSON.stringify(key))
	var head: String = JSON.stringify(clip, " ", false).trim_suffix("\n}")
	var file := FileAccess.open(OUT_DIR + clip_name + ".json", FileAccess.WRITE)
	if file == null:
		push_error("Cannot write %s" % clip_name)
		return false
	file.store_string("%s,\n \"keys\": [\n  %s\n ]\n}\n" % [head, ",\n  ".join(lines)])
	print("%s: %d keys, %.2f s" % [clip_name, keys.size(), start])
	return true


func _pose(skeleton: Skeleton3D, animation: Animation, time: float) -> void:
	for track in animation.get_track_count():
		var bone: int = skeleton.find_bone(String(animation.track_get_path(track).get_concatenated_subnames()))
		if bone < 0:
			continue
		match animation.track_get_type(track):
			Animation.TYPE_ROTATION_3D:
				skeleton.set_bone_pose_rotation(bone, animation.rotation_track_interpolate(track, time))
			Animation.TYPE_POSITION_3D:
				skeleton.set_bone_pose_position(bone, animation.position_track_interpolate(track, time))
	skeleton.force_update_all_bone_transforms()


func _key(skeleton: Skeleton3D, time: float) -> Dictionary:
	var turned: Dictionary[String, Quaternion] = {}
	var pose: Dictionary[String, Array] = {}
	for part in BONES:
		var bone: int = skeleton.find_bone(BONES[part][0])
		var rest: Quaternion = skeleton.get_bone_global_rest(bone).basis.get_rotation_quaternion()
		var turn: Quaternion = skeleton.get_bone_global_pose(bone).basis.get_rotation_quaternion() * rest.inverse()
		turn = _to_game * turn * _to_game.inverse()
		# The library rests in a T, the clips count the arms from straight down.
		if part in ["LeftArm", "LeftForearm", "LeftHand"]:
			turn = turn * Quaternion(Vector3.BACK, PI / 2.0)
		elif part in ["RightArm", "RightForearm", "RightHand"]:
			turn = turn * Quaternion(Vector3.BACK, -PI / 2.0)
		turned[part] = turn
		var parent: String = BONES[part][1]
		var local: Quaternion = turn if parent.is_empty() else turned[parent].inverse() * turn
		var angles: Vector3 = local.normalized().get_euler() * (180.0 / PI)
		pose[part] = _rounded(angles, 0.1)
	var hip: Vector3 = _to_game * skeleton.get_bone_global_pose(skeleton.find_bone("pelvis")).origin
	return {"t": snappedf(time, 0.001), "ease": "linear",
		"root": _rounded(hip - _hip_rest(skeleton), 0.001), "pose": pose}


func _hip_rest(skeleton: Skeleton3D) -> Vector3:
	return _to_game * skeleton.get_bone_global_rest(skeleton.find_bone("pelvis")).origin


func _rounded(value: Vector3, step: float) -> Array:
	return [snappedf(value.x, step), snappedf(value.y, step), snappedf(value.z, step)]
