extends SceneTree
## Turns a sketch of tools/anim_maker/sketches/ into a clip of data/animations/, and says what
## is wrong with it. See docs/animation_format.md#animation-maker.
##   godot --headless --path . -s res://tools/anim_maker/anim_maker.gd -- --sketch=bow_shot [--out=<file>]

const SKETCHES := "res://tools/anim_maker/sketches/%s.json"


func _initialize() -> void:
	await process_frame
	var options: Dictionary = {}
	for argument in OS.get_cmdline_user_args():
		options[argument.trim_prefix("--").get_slice("=", 0)] = argument.get_slice("=", 1)
	var path: String = SKETCHES % options.get("sketch", "")
	var sketch: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if not sketch is Dictionary:
		push_error("[AnimMaker] no sketch " + path)
		quit(1)
		return
	if not (sketch as Dictionary).has_all(["name", "body", "length"]):
		push_error("[AnimMaker] a sketch needs a name, a body and a length: " + path)
		quit(1)
		return
	var model: Node3D = VoxelGenModel.instantiate(sketch["body"])
	if model == null:
		push_error("[AnimMaker] no body %s" % sketch["body"])
		quit(1)
		return
	root.add_child(model)
	# loaded here: the script needs the autoloads of the game
	var beast: bool = model.get_meta("rig") != VoxelGenModel.RIG_HUMANOID
	var maker: RefCounted = load("res://tools/anim_maker/%s_maker.gd" % ("beast" if beast else "clip")).new()
	var clip: Dictionary = maker.make(sketch, model)
	var out: String = options.get("out", PoseAnimPlayer.ANIM_DIR + str(sketch["name"]) + ".json")
	var file := FileAccess.open(out, FileAccess.WRITE)
	if file == null:
		push_error("[AnimMaker] cannot write " + out)
		quit(1)
		return
	file.store_string(_write(clip))
	print("[AnimMaker] wrote %s: %d pictures" % [out, clip["keys"].size()])
	for line: String in maker.report:
		print("  %-26s %.1f at %.2f s" % [line, maker.report[line][0], maker.report[line][1]])
	quit()


## The clip as text, a line per picture: a change of the sketch stays readable in a diff.
static func _write(clip: Dictionary) -> String:
	var lines: PackedStringArray = []
	for name: String in clip:
		if name != "keys":
			lines.append(" %s: %s" % [JSON.stringify(name), JSON.stringify(clip[name])])
	var pictures: PackedStringArray = []
	var keys: Array = clip["keys"]
	for i in range(keys.size()):
		pictures.append("  " + JSON.stringify(keys[i], "", false))
	lines.append(" \"keys\": [\n%s\n ]" % ",\n".join(pictures))
	return "{\n%s\n}\n" % ",\n".join(lines)
