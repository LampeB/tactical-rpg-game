extends Node3D
## Pose-animation preview: renders a clip from data/animations/ on a model, as a
## contact sheet (side view + three-quarter view, one column per sampled time) or as a
## real-time loop for Movie Maker. Used to check an animation without launching a battle.
##
## Run (from the project root):
##   godot --path . res://tools/anim_preview/anim_preview.tscn -- --anim=attack_slash \
##       [--model=<path to .glb> | --model=csg [--front-minus-z]] [--frames=8] [--sword | --weapon=res://...gltf] [--out=<dir>]
##   Writes <out>/<anim>_sheet.png and quits.
## Video: add --write-movie <file.avi> --fixed-fps 30 before "--" and pass --play:
##   the clip is played twice in real time, then the tool quits.
## Bow: --bow[=longbow] puts one in the left hand; its string and an arrow follow the events
##   "grab", "nock" and "release" of the clip.
## A .glb model is loaded at runtime (VoxelGen parts are renamed to the battle names,
## humanoid or four-legged, by VoxelGenModel.prepare).

const CELL := Vector2i(360, 440)
const SPEED := 22.0  ## Of an arrow, metres per second.

var _args: Dictionary = {}
var _model: Node3D = null
var _player: PoseAnimPlayer = null
var _camera: Camera3D = null
var _label: Label = null
var _vp: SubViewport = null
var _string: BowString = null
var _bow: Node3D = null
var _arrow: Node3D = null
var _flight: Vector3 = Vector3.BACK
var _left_at: Vector3 = Vector3.ZERO


func _ready() -> void:
	process_priority = 1  # after the player: the string goes where the fist is now
	for a in OS.get_cmdline_user_args():
		var s: String = a.trim_prefix("--")
		var eq: int = s.find("=")
		if eq >= 0:
			_args[s.substr(0, eq)] = s.substr(eq + 1)
		else:
			_args[s] = "1"
	# Everything renders into a fixed-size SubViewport, whatever the window size.
	_vp = SubViewport.new()
	_vp.size = CELL
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	var screen := TextureRect.new()
	screen.texture = _vp.get_texture()
	add_child(screen)
	_build_stage()
	_model = _load_model(String(_args.get("model", "")))
	_vp.add_child(_model)
	if _args.has("weapon"):
		_attach_weapon(String(_args["weapon"]))
	elif _args.has("bow"):
		_attach_bow("bow" if String(_args["bow"]) == "1" else String(_args["bow"]))
	elif _args.has("sword"):
		_attach_sword()
	_player = PoseAnimPlayer.new()
	add_child(_player)
	_player.front_is_minus_z = _args.has("front-minus-z")
	_player.bind(_model)
	var anim: String = String(_args.get("anim", "attack_slash"))
	var clip: Dictionary = PoseAnimPlayer.load_clip(anim)
	if clip.is_empty():
		push_error("[AnimPreview] no clip " + anim)
		get_tree().quit(1)
		return
	if _string and not (clip.get("events", {}) as Dictionary).has_all(["grab", "nock", "release"]):
		push_error("[AnimPreview] --bow needs a clip with the events grab, nock and release")
		get_tree().quit(1)
		return
	_player.set_clip_data(clip)
	if _args.has("play"):
		_play_loop(anim)
	else:
		_render_sheet.call_deferred(anim)


func _build_stage() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.16, 0.17, 0.2)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.55, 0.6)
	e.ambient_light_energy = 0.8
	env.environment = e
	_vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-50), deg_to_rad(35), 0)
	sun.light_energy = 1.4
	_vp.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(6, 6)
	floor_mesh.mesh = plane
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.3, 0.31, 0.33)
	floor_mesh.material_override = fm
	_vp.add_child(floor_mesh)
	# a 0.5 m grid of thin lines on the floor, to read distances and the lunge
	for i in range(-6, 7):
		for dir in [0, 1]:
			var line := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(6, 0.004, 0.012) if dir == 0 else Vector3(0.012, 0.004, 6)
			line.mesh = box
			line.position = Vector3(0, 0.002, i * 0.5) if dir == 0 else Vector3(i * 0.5, 0.002, 0)
			var lm := StandardMaterial3D.new()
			lm.albedo_color = Color(0.4, 0.42, 0.45)
			line.material_override = lm
			_vp.add_child(line)
	_camera = Camera3D.new()
	_camera.fov = 40
	_vp.add_child(_camera)
	_label = Label.new()
	_label.position = Vector2(10, 8)
	_label.add_theme_font_size_override("font_size", 22)
	_vp.add_child(_label)


func _load_model(path: String) -> Node3D:
	if path.is_empty() or path == "csg":
		return CSGCharacterFactory.create_humanoid(Color(0.6, 0.55, 0.5))
	if path.begins_with("res://"):
		var model: Node3D = VoxelGenModel.instantiate(path)
		if model:
			return model
		push_error("[AnimPreview] cannot load " + path)
		return CSGCharacterFactory.create_humanoid(Color(0.6, 0.55, 0.5))
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		push_error("[AnimPreview] cannot load " + path)
		return CSGCharacterFactory.create_humanoid(Color(0.6, 0.55, 0.5))
	var root: Node3D = doc.generate_scene(state) as Node3D
	VoxelGenModel.prepare(root)  # battle part names (humanoid or four-legged)
	return root


func _attach_sword() -> void:
	## A VoxelGen sword in the right hand, attached like a battle weapon.
	var marker: Node3D = PoseAnimPlayer.add_hand_attach(_model)
	var sword: Node3D = HeroGear.make_weapon("sword")
	if marker and sword:
		marker.add_child(sword)


func _attach_bow(bow: String) -> void:
	_bow = HeroGear.make_weapon(bow)
	var hand: Node3D = PoseAnimPlayer.add_hand_attach(_model, "Left")
	if _bow == null or hand == null:
		push_error("[AnimPreview] cannot attach the bow " + bow)
		return
	hand.add_child(_bow)
	PoseAnimPlayer.add_hand_attach(_model)
	_string = BowString.add_to(_bow)
	_arrow = HeroGear.make_weapon("arrow")
	if _string == null or _arrow == null:
		push_error("[AnimPreview] no string on %s, or no arrow" % bow)
		_string = null
		return
	_vp.add_child(_arrow)


## The string and the arrow at time `t` of the clip.
func _place_arrow(t: float) -> void:
	if _string == null:
		return
	var events: Dictionary = _player._clip["events"]
	var fist: Vector3 = (_model.find_child("RightHandAttach", true, false) as Node3D).global_position
	var grip: Vector3 = _bow.global_position
	var way: Vector3 = (grip - fist).normalized()
	var release: float = events["release"]
	_arrow.visible = t >= float(events["grab"]) and t < release + 0.5
	if t < float(events["nock"]):
		# out of the quiver, notch up, then along the bow
		var part: float = smoothstep(float(events["grab"]), float(events["nock"]), t)
		way = Vector3(0.1, -1.0, -0.15).normalized().slerp(way, part)
	elif t <= release:
		_string.pull_to(fist)
		_flight = way
		_left_at = fist
	else:
		_string.release()
		way = _flight
		fist = _left_at + way * SPEED * (t - release)
	_arrow.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, way)), fist)


func _attach_weapon(path: String) -> void:
	## A game weapon scene, attached as the battle attaches it (RightHandAttach marker).
	var marker: Node3D = PoseAnimPlayer.add_hand_attach(_model)
	var scene: PackedScene = load(path) as PackedScene
	if marker == null or scene == null:
		push_error("[AnimPreview] cannot attach weapon " + path)
		return
	var weapon: Node3D = scene.instantiate()
	weapon.scale = Vector3.ONE * 0.8
	marker.add_child(weapon)


func _process(_delta: float) -> void:
	if _player and _player.is_playing():
		_place_arrow(_player._time)


func _set_view(view: int) -> void:
	## 0 = side (as in battle, model facing right), 1 = three-quarter front.
	## --cam=x,y,z --look=x,y,z override the camera (e.g. a close-up on a hand).
	if _args.has("cam"):
		var c: PackedFloat64Array = String(_args["cam"]).split_floats(",")
		var l: PackedFloat64Array = String(_args.get("look", "0,1,0")).split_floats(",")
		_camera.position = Vector3(c[0], c[1], c[2])
		if view == 1:
			_camera.position = Vector3(c[0] * 0.4, c[1], absf(c[0]) * 1.1)
		_camera.look_at(Vector3(l[0], l[1], l[2]))
		return
	var target := Vector3(0, 0.95, 0.15)
	var front_sign: float = -1.0 if _player.front_is_minus_z else 1.0
	if view == 0:
		_camera.position = Vector3(-4.2, 1.2, 0.15)
	else:
		_camera.position = Vector3(-2.6, 1.5, 3.2 * front_sign)
	_camera.look_at(target)


func _render_sheet(anim: String) -> void:
	var frames: int = int(_args.get("frames", "8"))
	var length: float = _player.get_length()
	var times: Array[float] = []
	for i in frames:
		times.append(length * float(i) / float(maxi(frames - 1, 1)))
	var events: Dictionary = _player._clip.get("events", {})
	for ev in events:
		if not times.has(float(events[ev])):
			times.append(float(events[ev]))
	times.sort()
	var sheet := Image.create(CELL.x * times.size(), CELL.y * 2, false, Image.FORMAT_RGB8)
	for view in 2:
		_set_view(view)
		for i in times.size():
			var t: float = times[i]
			_player.apply_at(t)
			_place_arrow(t)
			var tag: String = ""
			for ev in events:
				if is_equal_approx(float(events[ev]), t):
					tag = "  [" + String(ev) + "]"
			_label.text = "%s  t=%.2fs%s" % [anim, t, tag]
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var img: Image = _vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i(i * CELL.x, view * CELL.y))
	var out_dir: String = String(_args.get("out", OS.get_user_data_dir()))
	DirAccess.make_dir_recursive_absolute(out_dir)
	var out: String = out_dir.path_join(anim + "_sheet.png")
	sheet.save_png(out)
	print("[AnimPreview] wrote ", out)
	get_tree().quit()


func _play_loop(anim: String) -> void:
	_set_view(int(_args.get("view", "0")))
	_label.text = anim
	for i in 2:
		_player.play(anim)
		await _player.finished
		await get_tree().create_timer(0.4).timeout
	get_tree().quit()
