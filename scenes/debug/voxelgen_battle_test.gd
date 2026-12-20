extends Node
## Rendering test: a real battle (mission_easy_01) with VoxelGen assets.
## - Background: a pillared hall built from the VoxelGen kit (floor, walls, pillars,
##   chandeliers, torches), instead of the forest clearing.
## - Heroes: VoxelGen characters instead of the CSG/voxel models.
## The .glb files are loaded at runtime from the VoxelGen repo (nothing is copied here):
##   env VOXELGEN_ASSETS, else <this project>/../VoxelGen/godot/assets
## Build them first in VoxelGen:  python -m voxelgen.build
## Run:  godot --path . res://scenes/debug/voxelgen_battle_test.tscn
## Screenshots and quit:  ... -- --shots=<dir>
## Another enemy model for every enemy:  ... -- --enemy=gorilla4
## Play the whole fight with the capture driver (menu browsing, poses, action shots):
##   ... --write-movie out.avi --fixed-fps 30 -- --autoplay [--enemy=gorilla4]

func _ready() -> void:
	# The battle is pushed over this scene, which gets stashed: the driver lives on root.
	var driver := VoxelGenBattleDriver.new()
	get_tree().root.add_child.call_deferred(driver)


class VoxelGenBattleDriver:
	extends Node

	const HALL_HALF_X := 12.0
	const HALL_HALF_Z := 8.0
	const WALL_H := 3.0
	const HEROES := {"warrior": "body_warrior", "mage": "body_female", "rogue": "body_male"}
	const ENEMIES := {"wolf": "wolf"}
	const PART_NAMES := {
		"hips": "Hip", "torso": "Chest", "neck": "Neck", "head": "Head",
		"upper_arm_l": "LeftArm", "lower_arm_l": "LeftForearm", "hand_l": "LeftHand",
		"upper_arm_r": "RightArm", "lower_arm_r": "RightForearm", "hand_r": "RightHand",
		"upper_leg_l": "LeftThigh", "lower_leg_l": "LeftLeg", "foot_l": "LeftFoot",
		"upper_leg_r": "RightThigh", "lower_leg_r": "RightLeg", "foot_r": "RightFoot",
	}

	var _assets_dir: String = ""
	var _scenes: Dictionary = {}
	var _shader: Shader = null
	var _surface_table: Dictionary = {}
	var _materials: Dictionary = {}
	var _shots_dir: String = ""
	var _phase: int = 0
	var _frames: int = 0
	var _shot_index: int = 0
	var _swapped: bool = false
	var _enemy_override: String = ""
	var _movie: bool = false
	var _autoplay: bool = false
	var _t: float = 0.0
	var _turn_t: float = -1.0
	var _step: int = 0

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		_assets_dir = OS.get_environment("VOXELGEN_ASSETS")
		if _assets_dir.is_empty():
			_assets_dir = ProjectSettings.globalize_path("res://").path_join("../VoxelGen/godot/assets").simplify_path()
		for arg in OS.get_cmdline_user_args():
			if arg == "--movie":
				_movie = true
			if arg == "--autoplay":
				_autoplay = true
			if arg.begins_with("--enemy="):
				_enemy_override = arg.trim_prefix("--enemy=")
			if arg.begins_with("--shots="):
				_shots_dir = arg.trim_prefix("--shots=")
				DirAccess.make_dir_recursive_absolute(_shots_dir)
		print("[VoxelGenTest] assets: ", _assets_dir)
		_load_surfaces()
		GameManager.new_game()
		var mission: MissionData = load("res://data/missions/mission_easy_01.tres")
		var encounter: EncounterData = MissionLauncher.resolve_encounter(mission)
		GameManager.preloaded_battle_bg = _build_hall()
		GameManager.preloaded_battle_arena_center = MissionLauncher.BATTLE_ARENA_CENTER
		GameManager.preloaded_battle_arena_rotation = 0.0
		var party_inv: Dictionary = GameManager.party.grid_inventories if GameManager.party else {}
		var data: Dictionary = MissionLauncher.build_battle_data(mission, encounter, party_inv)
		SceneManager.push_scene("res://scenes/battle/battle.tscn", data)
		if _autoplay:
			# The capture driver plays the whole fight (menu browsing, poses, action shots)
			var capture: Node = preload("res://tools/capture/battle_capture_driver.gd").new()
			capture.name = "BattleCaptureDriver"
			get_tree().root.add_child.call_deferred(capture)

	# --- assets -----------------------------------------------------------------

	func _instance(asset: String) -> Node3D:
		if not _scenes.has(asset):
			var path: String = _assets_dir.path_join(asset + ".glb")
			var doc := GLTFDocument.new()
			var state := GLTFState.new()
			if doc.append_from_file(path, state) != OK:
				push_error("[VoxelGenTest] cannot load " + path + " (run python -m voxelgen.build in VoxelGen)")
				_scenes[asset] = null
			else:
				var root: Node = doc.generate_scene(state)
				var packed := PackedScene.new()
				for c in root.get_children():
					_set_owner_recursive(c, root)
				packed.pack(root)
				root.free()
				_scenes[asset] = packed
		var scene: PackedScene = _scenes[asset]
		if scene == null:
			return Node3D.new()
		var node: Node3D = scene.instantiate()
		_apply_surfaces(node)
		return node

	func _set_owner_recursive(node: Node, owner_node: Node) -> void:
		node.owner = owner_node
		for c in node.get_children():
			_set_owner_recursive(c, owner_node)

	func _load_surfaces() -> void:
		var code_path: String = _assets_dir.path_join("../shaders/voxel_surface.gdshader").simplify_path()
		var f := FileAccess.open(code_path, FileAccess.READ)
		if f:
			_shader = Shader.new()
			_shader.code = f.get_as_text()
		var rough := PackedFloat32Array()
		var metal := PackedFloat32Array()
		var porous := PackedFloat32Array()
		rough.resize(32)
		rough.fill(0.9)
		metal.resize(32)
		porous.resize(32)
		porous.fill(1.0)
		var t := FileAccess.open(_assets_dir.path_join("surfaces.json"), FileAccess.READ)
		if t:
			var parsed: Variant = JSON.parse_string(t.get_as_text())
			var surfaces: Array = (parsed as Dictionary)["surfaces"]
			for i in mini(surfaces.size(), 32):
				var s: Dictionary = surfaces[i]
				rough[i] = s["roughness"]
				metal[i] = s["metallic"]
				porous[i] = 1.0 if s["porous"] else 0.0
		_surface_table = {"rough": rough, "metal": metal, "porous": porous}

	func _material_for(texture: Texture2D) -> ShaderMaterial:
		if not _materials.has(texture):
			var m := ShaderMaterial.new()
			m.shader = _shader
			m.set_shader_parameter("surf_roughness", _surface_table["rough"])
			m.set_shader_parameter("surf_metallic", _surface_table["metal"])
			m.set_shader_parameter("surf_porous", _surface_table["porous"])
			if texture != null:
				m.set_shader_parameter("albedo_tex", texture)
			_materials[texture] = m
		return _materials[texture]

	func _apply_surfaces(node: Node) -> void:
		if _shader != null and node is MeshInstance3D:
			var mi: MeshInstance3D = node
			for i in mi.mesh.get_surface_count():
				var mat: Material = mi.mesh.surface_get_material(i)
				if mat is StandardMaterial3D and (mat as StandardMaterial3D).emission_enabled:
					(mat as StandardMaterial3D).vertex_color_use_as_albedo = true
					(mat as StandardMaterial3D).emission_energy_multiplier = 4.0
				elif mat is StandardMaterial3D or mat == null:
					var tex: Texture2D = (mat as StandardMaterial3D).albedo_texture if mat != null else null
					mi.set_surface_override_material(i, _material_for(tex))
		for c in node.get_children():
			_apply_surfaces(c)

	# --- the hall ---------------------------------------------------------------

	func _spawn(parent: Node3D, asset: String, pos: Vector3, rot_y: float = 0.0, rot_x: float = 0.0) -> Node3D:
		var n: Node3D = _instance(asset)
		n.position = pos
		n.rotation = Vector3(rot_x, rot_y, 0.0)
		parent.add_child(n)
		return n

	func _steps(half: float) -> Array[float]:
		var out: Array[float] = []
		var t: float = -half + 1.0
		while t < half:
			out.append(t)
			t += 2.0
		return out

	func _build_hall() -> Node3D:
		var hall := Node3D.new()
		hall.name = "BattleBackground"
		hall.position = MissionLauncher.BATTLE_ARENA_CENTER
		var xs: Array[float] = _steps(HALL_HALF_X)
		var zs: Array[float] = _steps(HALL_HALF_Z)
		var top: float = 2.0 * WALL_H
		for x in xs:
			for z in zs:
				_spawn(hall, "floor_tile", Vector3(x, -0.25, z))
				_spawn(hall, "ceiling_tile", Vector3(x, top + 0.25, z), 0.0, PI)
		var wx: float = HALL_HALF_X + 0.25
		var wz: float = HALL_HALF_Z + 0.25
		for row in 2:
			var y: float = row * WALL_H
			var seg: String = "wall_segment" if row == 0 else "wall_upper"
			for x in xs:
				var arch: bool = row == 0 and absf(x) < 1.5
				_spawn(hall, "wall_arch" if arch else seg, Vector3(x, y, -wz), 0.0)
				_spawn(hall, "wall_arch" if arch else seg, Vector3(x, y, wz), PI)
			for z in zs:
				var arch_z: bool = row == 0 and absf(z) < 1.5
				_spawn(hall, "wall_arch" if arch_z else seg, Vector3(-wx, y, z), PI / 2)
				_spawn(hall, "wall_arch" if arch_z else seg, Vector3(wx, y, z), -PI / 2)
		# dark recesses behind the four doorways
		var recess_mat := StandardMaterial3D.new()
		recess_mat.albedo_color = Color(0.02, 0.02, 0.025)
		for spot in [[Vector3(0, 1.6, -wz - 0.45), Vector3(3.2, 3.4, 0.3)], [Vector3(0, 1.6, wz + 0.45), Vector3(3.2, 3.4, 0.3)],
				[Vector3(-wx - 0.45, 1.6, 0), Vector3(0.3, 3.4, 3.2)], [Vector3(wx + 0.45, 1.6, 0), Vector3(0.3, 3.4, 3.2)]]:
			var box := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = spot[1]
			bm.material = recess_mat
			box.mesh = bm
			box.position = spot[0]
			hall.add_child(box)
		# two rows of pillars framing the fight (z = +-6.5), torches on their inner face
		for px in [-9.0, -4.5, 0.0, 4.5, 9.0]:
			for pz in [-6.5, 6.5]:
				_spawn(hall, "pillar", Vector3(px, 0, pz))
				_spawn(hall, "pillar_top", Vector3(px, WALL_H, pz))
				var face: float = 1.0 if pz < 0.0 else -1.0
				_torch(hall, Vector3(px, 1.6, pz + face * 0.31), 0.0 if face > 0.0 else PI, false)
		for tx in [-10.0, -6.0, -2.0, 2.0, 6.0, 10.0]:
			_torch(hall, Vector3(tx, 1.35, -HALL_HALF_Z), 0.0, true)
			_torch(hall, Vector3(tx, 1.35, HALL_HALF_Z), PI, true)
		for cx in [-6.0, 0.0, 6.0]:
			_spawn(hall, "chandelier", Vector3(cx, top - 1.6, 0.0))
			var l := OmniLight3D.new()
			l.position = Vector3(cx, top - 1.1, 0.0)
			l.light_color = Color(1.0, 0.72, 0.45)
			l.light_energy = 1.6
			l.omni_range = 11.0
			l.omni_attenuation = 1.3
			l.shadow_enabled = true
			hall.add_child(l)
		# props in the corners
		_spawn(hall, "chest_open", Vector3(HALL_HALF_X - 0.6, 0, -3.0), -PI / 2)
		_spawn(hall, "chest_v2", Vector3(HALL_HALF_X - 0.6, 0, 3.0), -PI / 2)
		_spawn(hall, "barrel", Vector3(-HALL_HALF_X + 0.6, 0, -6.6), 0.3)
		_spawn(hall, "barrel", Vector3(-HALL_HALF_X + 0.6, 0, -5.8), 1.1)
		_spawn(hall, "barrel", Vector3(-HALL_HALF_X + 1.3, 0, -6.2), 2.0)
		return hall

	func _torch(parent: Node3D, wall_point: Vector3, rot_y: float, shadows: bool) -> void:
		var forward := Vector3(sin(rot_y), 0, cos(rot_y))
		_spawn(parent, "torch", wall_point + forward * 0.11, rot_y)
		var light := OmniLight3D.new()
		light.position = wall_point + forward * 0.2 + Vector3(0, 0.5, 0)
		light.light_color = Color(1.0, 0.62, 0.32)
		light.light_energy = 1.1
		light.omni_range = 7.0
		light.shadow_enabled = shadows
		parent.add_child(light)

	# --- battle hooks -----------------------------------------------------------

	func _dungeon_lighting(battle: Node) -> void:
		var world: Node = battle.get("_battle_world")
		for n in ["BattleLight", "BattleMoon", "BattleEnv"]:
			var old: Node = world.get_node_or_null(n)
			if old:
				world.remove_child(old)
				old.queue_free()
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.01, 0.01, 0.015)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.35, 0.4, 0.55)
		env.ambient_light_energy = 0.3
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.ssao_enabled = true
		env.ssao_radius = 0.6
		env.glow_enabled = true
		var we := WorldEnvironment.new()
		we.name = "BattleEnv"
		we.environment = env
		world.add_child(we)

	func _swap_heroes(battle: Node) -> void:
		var sprites: Dictionary = _get_sprites(battle)
		for entity in sprites.keys():
			var ce: CombatEntity = entity
			if ce.is_player and ce.character_data != null:
				var asset: String = HEROES.get(ce.character_data.id, "body_male")
				_swap_model(sprites[entity], _instance(asset), PI / 2.0)
			elif not ce.is_player and not _enemy_override.is_empty():
				_swap_model(sprites[entity], _instance(_enemy_override), -PI / 2.0)
			elif not ce.is_player and ce.enemy_data != null and ENEMIES.has(ce.enemy_data.id):
				_swap_model(sprites[entity], _instance(ENEMIES[ce.enemy_data.id]), -PI / 2.0)

	func _swap_model(sprite: Node3D, model: Node3D, facing: float) -> void:
		var old_model: Node = sprite.get("_model")
		var old_animator: Node = sprite.get("_animator")
		if old_model:
			old_model.queue_free()
		if old_animator:
			old_animator.queue_free()
		for src in PART_NAMES:
			var part: Node = model.find_child(src, true, false)
			if part:
				part.name = PART_NAMES[src]
		model.name = "VoxelGenModel"
		model.set_meta("pose_rig", true)  # attacks use the keyframed clips in data/animations/
		model.rotation.y = facing
		sprite.add_child(model)
		sprite.set("_model", model)
		for field in ["_hip:Hip", "_chest:Chest", "_left_arm:LeftArm", "_right_arm:RightArm",
				"_left_forearm:LeftForearm", "_right_forearm:RightForearm",
				"_left_hand:LeftHand", "_right_hand:RightHand",
				"_left_thigh:LeftThigh", "_right_thigh:RightThigh",
				"_left_calf:LeftLeg", "_right_calf:RightLeg",
				"_left_foot:LeftFoot", "_right_foot:RightFoot"]:
			var pair: PackedStringArray = (field as String).split(":")
			sprite.set(pair[0], model.find_child(pair[1], true, false))
		sprite.set("_belly", null)
		sprite.set("_has_limbs", sprite.get("_left_arm") != null and sprite.get("_right_arm") != null)
		if facing > 0.0:
			# heroes: weapon props are not in the repo, so a placeholder sword in the hand
			var marker: Node3D = PoseAnimPlayer.add_hand_attach(model)
			if marker:
				marker.add_child(PlaceholderSword.build())
		var animator := ModelAnimator.new()
		sprite.add_child(animator)
		animator.setup(model)
		sprite.set("_animator", animator)

	# --- movie mode (run with --write-movie <file> --fixed-fps 30) ------------------
	# Plays the first player turn by itself: attack menu, target, attack, then lets the
	# enemies act, and ends on a slow orbit around the first enemy.

	func _movie_script(battle: Node, delta: float) -> void:
		_t += delta
		if _t > 0.6 and TutorialManager.get("_is_showing"):
			TutorialManager.call("_dismiss")
		var orch: Node = _orch(battle)
		if orch == null:
			return
		if _turn_t < 0.0:
			if _t > 1.0 and orch.get("_state") == 1:
				_turn_t = _t
			return
		var dt: float = _t - _turn_t
		if _step == 0 and dt > 1.5:
			orch.call("_on_action_category_fwd", Enums.CombatAction.ATTACK)
			_step = 1
		elif _step == 1 and dt > 3.0:
			orch.call("_on_action_chosen", Enums.CombatAction.ATTACK, null, Enums.TargetType.SINGLE_ENEMY, null)
			_step = 2
		elif _step == 2 and dt > 4.2:
			var sprites: Dictionary = _get_sprites(battle)
			for e in sprites.keys():
				if not (e as CombatEntity).is_player:
					orch.call("_on_sprite_clicked", e)
					break
			_step = 3
		elif _step == 3 and dt > 12.0:
			_step = 4
		elif _step == 4:
			# orbit around the first enemy for 5 s, then quit
			var sprites2: Dictionary = _get_sprites(battle)
			var target: Vector3 = MissionLauncher.BATTLE_ARENA_CENTER + Vector3(3, 0, -3)
			for e in sprites2.keys():
				if not (e as CombatEntity).is_player:
					target = (sprites2[e] as Node3D).global_position
					break
			var cam: Camera3D = battle.get("_battle_camera")
			var a: float = (dt - 12.0) / 5.0
			var ang: float = PI * 0.7 + a * PI * 0.6
			cam.fov = 50.0
			cam.global_position = target + Vector3(cos(ang) * 2.7, 1.5, sin(ang) * 2.7)
			cam.look_at(target + Vector3(0, 0.8, 0))
			if a >= 1.0:
				get_tree().quit()

	# --- screenshot mode ---------------------------------------------------------

	func _snap(tag: String) -> void:
		var path: String = _shots_dir.path_join("%02d_%s.png" % [_shot_index, tag])
		get_viewport().get_texture().get_image().save_png(path)
		print("[VoxelGenTest] saved ", path)
		_shot_index += 1

	func _process(delta: float) -> void:
		var battle: Node = get_tree().current_scene
		if battle == null or not battle.has_method("_start_battle"):
			return
		_frames += 1
		if not _swapped and _get_sprites(battle) != null and not (_get_sprites(battle) as Dictionary).is_empty():
			_swapped = true
			_dungeon_lighting(battle)
			_swap_heroes(battle)
		if _movie:
			_movie_script(battle, delta)
			return
		if _shots_dir.is_empty():
			return
		match _phase:
			0:
				if _frames == 4:
					_snap("intro")
				if _frames == 8 and TutorialManager.get("_is_showing"):
					TutorialManager.call("_dismiss")
				if _frames > 10 and _orch(battle) != null and _orch(battle).get("_state") == 1:
					_phase = 1
					_frames = 0
				if _frames > 120:
					_snap("stuck")
					get_tree().quit()
			1:
				if _frames == 4:
					_snap("tour_joueur")
				if _frames == 5:
					_orch(battle).call("_on_action_category_fwd", Enums.CombatAction.ATTACK)
				if _frames == 9:
					_snap("camera_attaque")
				if _frames == 10:
					_orch(battle).call("_on_action_chosen", Enums.CombatAction.ATTACK, null, Enums.TargetType.SINGLE_ENEMY, null)
				if _frames == 13:
					_snap("choix_cible")
				if _frames == 14:
					var sprites: Dictionary = _get_sprites(battle)
					for e in sprites.keys():
						if not (e as CombatEntity).is_player:
							_orch(battle).call("_on_sprite_clicked", e)
							break
				if _frames in [16, 18, 21, 25, 30, 36]:
					_snap("attaque")
				if _frames == 38:
					_phase = 2
					_frames = 0
			2:
				# extra close-ups, camera placed by hand
				var cam: Camera3D = battle.get("_battle_camera")
				var c: Vector3 = MissionLauncher.BATTLE_ARENA_CENTER
				if _frames == 1:
					cam.position = c + Vector3(-1.2, 1.5, -0.2)
					cam.look_at(c + Vector3(-4.0, 1.1, -0.6))
					cam.fov = 45.0
				if _frames == 4:
					_snap("heros_de_face")
				if _frames == 5:
					cam.position = c + Vector3(0.2, 1.6, -2.4)
					cam.look_at(c + Vector3(3.0, 1.0, -1.0))
				if _frames == 8:
					_snap("loup_gros_plan")
				if _frames == 9:
					cam.position = c + Vector3(-8.5, 2.6, 3.5)
					cam.look_at(c + Vector3(1.0, 0.8, 0.0))
					cam.fov = 60.0
				if _frames == 12:
					_snap("vue_ensemble")
				if _frames > 13:
					get_tree().quit()


	## Sprites live in the battle's CombatOrchestrator since the orchestrator refactor.
	func _get_sprites(battle: Node) -> Variant:
		var orch: Node = _orch(battle)
		if orch == null:
			return null
		return orch.get("_entity_sprites")


	## The battle's CombatOrchestrator, or null until battle._start_battle() ran.
	func _orch(battle: Node) -> Node:
		var orch: Variant = battle.get("_orchestrator")
		return orch as Node if orch is Node else null
