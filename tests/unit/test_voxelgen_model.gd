extends GutTest
## Unit tests for VoxelGenModel (VoxelGen glb -> battle-ready rig) and for the
## factory loading Kael from the VoxelGen model.

const KAEL_GLB := "res://assets/voxelgen/characters/hero_warrior.glb"

var _nodes: Array[Node] = []


func after_each() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()


func _keep(n: Node) -> Node:
	_nodes.append(n)
	return n


func test_instantiate_kael_has_all_battle_parts() -> void:
	var model: Node3D = _keep(VoxelGenModel.instantiate(KAEL_GLB)) as Node3D
	assert_not_null(model, "Kael's glb should instantiate")
	if model == null:
		return
	for battle_name in VoxelGenModel.PART_NAMES.values():
		assert_not_null(model.find_child(battle_name, true, false), "missing part %s" % battle_name)
	# BattleSprite and ModelAnimator rely on the limb chains, not only the names
	for chain in [["Hip", "Chest", "LeftArm", "LeftForearm", "LeftHand"],
			["Hip", "Chest", "RightArm", "RightForearm", "RightHand"],
			["Hip", "LeftThigh", "LeftLeg", "LeftFoot"],
			["Hip", "RightThigh", "RightLeg", "RightFoot"]]:
		for i in range(1, chain.size()):
			var child: Node = model.find_child(chain[i], true, false)
			if child:
				assert_eq(String(child.get_parent().name), chain[i - 1],
						"%s should be under %s" % [chain[i], chain[i - 1]])


func test_instantiate_kael_is_pose_rig_with_hand_attach() -> void:
	var model: Node3D = _keep(VoxelGenModel.instantiate(KAEL_GLB)) as Node3D
	assert_not_null(model)
	if model == null:
		return
	assert_eq(model.name, "VoxelGenModel")
	assert_true(model.get_meta("pose_rig", false), "pose_rig meta should be set")
	var hand: Node = model.find_child("RightHand", true, false)
	assert_not_null(hand)
	if hand:
		var marker: Node3D = hand.get_node_or_null("RightHandAttach") as Node3D
		assert_not_null(marker, "weapon marker missing")
		if marker:
			# placed on the glb's grip socket (hand_r extras), not the fallback offset
			assert_true(marker.position.is_equal_approx(PoseAnimPlayer._vec(PoseAnimPlayer.get_socket(hand, "grip")["pos"])),
					"marker on grip socket, got %s" % marker.position)
			assert_between(marker.position.y, -0.13, -0.08, "in the middle of the fist")


func test_instantiate_missing_path_returns_null() -> void:
	assert_null(VoxelGenModel.instantiate("res://does/not/exist.glb"))


func test_prepare_renames_hand_built_tree() -> void:
	var root: Node3D = _keep(Node3D.new()) as Node3D
	var hips := Node3D.new()
	hips.name = "hips"
	root.add_child(hips)
	var hand := Node3D.new()
	hand.name = "hand_r"
	hips.add_child(hand)
	VoxelGenModel.prepare(root)
	assert_not_null(root.find_child("Hip", true, false), "hips -> Hip")
	assert_not_null(root.find_child("RightHand", true, false), "hand_r -> RightHand")
	assert_not_null(hand.get_node_or_null("RightHandAttach"), "marker added on RightHand")
	assert_true(root.get_meta("pose_rig", false))


func test_factory_loads_kael_from_voxelgen() -> void:
	GameManager.new_game()
	var char_data: CharacterData = GameManager.party.roster["warrior"]
	var model: Node3D = _keep(CSGCharacterFactory.create_from_character(char_data)) as Node3D
	assert_not_null(model)
	if model:
		assert_eq(model.name, "VoxelGenModel", "Kael should come from the VoxelGen glb")


func test_factory_loads_every_hero_from_voxelgen() -> void:
	GameManager.new_game()
	for id in ["warrior", "mage", "rogue"]:
		var char_data: CharacterData = GameManager.party.roster[id]
		var model: Node3D = _keep(CSGCharacterFactory.create_from_character(char_data)) as Node3D
		assert_not_null(model)
		if model:
			assert_eq(model.name, "VoxelGenModel", "%s should come from VoxelGen" % id)
			assert_false(model.has_meta("silhouette"), "%s should not be a silhouette" % id)


func test_factory_every_enemy_uses_its_voxelgen_model() -> void:
	# Every enemy in data/enemies has its own VoxelGen model, none is a silhouette.
	var dir := DirAccess.open("res://data/enemies")
	assert_not_null(dir)
	if dir == null:
		return
	var count: int = 0
	for file in dir.get_files():
		if not file.ends_with(".tres"):
			continue
		var data: EnemyData = load("res://data/enemies/" + file) as EnemyData
		assert_true(CSGCharacterFactory.VOXELGEN_ENEMY_MAP.has(data.id), "%s has no VoxelGen model" % data.id)
		var model: Node3D = _keep(CSGCharacterFactory.create_from_enemy(data)) as Node3D
		assert_not_null(model)
		if model:
			assert_eq(model.name, "VoxelGenModel", "%s should come from VoxelGen" % data.id)
			assert_false(model.has_meta("silhouette"), "%s should not be a silhouette" % data.id)
			assert_almost_eq(model.scale.y, data.model_scale, 0.001)
		count += 1
	assert_eq(count, 13)


func test_silhouette_is_grey_pose_rig_of_the_asked_height() -> void:
	var model: Node3D = _keep(CSGCharacterFactory.create_silhouette(2.8)) as Node3D
	assert_not_null(model)
	if model:
		assert_true(model.get_meta("silhouette", false))
		assert_true(model.get_meta("pose_rig", false), "the silhouette is a pose rig")
		assert_almost_eq(model.scale.y, 2.8 / CSGCharacterFactory.SILHOUETTE_BODY_HEIGHT, 0.001)
		var mesh: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
		assert_eq((mesh.material_override as StandardMaterial3D).albedo_color,
				CSGCharacterFactory.SILHOUETTE_COLOR)


func test_hall_builds_every_kit_piece() -> void:
	var hall: Node3D = _keep(VoxelGenHall.build()) as Node3D
	assert_eq(hall.position, MissionLauncher.BATTLE_ARENA_CENTER)
	assert_gt(hall.get_child_count(), 200, "hall should hold the floor, walls, pillars and props")
	for piece in ["floor_tile", "ceiling_tile", "wall_segment", "wall_upper", "wall_arch",
			"pillar", "pillar_top", "torch", "chandelier", "chest_open", "chest_v2", "barrel"]:
		for file in StonePattern.files(piece):
			var scene: Node3D = VoxelGenHall.instance({}, file)
			assert_not_null(scene, "kit piece %s should load" % file)
			if scene:
				scene.free()


func test_stones_are_painted_in_a_sharp_texture() -> void:
	for piece in StonePattern.GROUNDS + StonePattern.WALLS:
		var file: String = StonePattern.files(piece)[0]
		var dir: String = "village" if piece == "cobble_tile" else "kit"
		var model: Node = _keep((load("res://assets/voxelgen/%s/%s.glb" % [dir, file]) as PackedScene).instantiate())
		var mesh: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
		var material: StandardMaterial3D = mesh.mesh.surface_get_material(0)
		assert_not_null(material.albedo_texture, file)
		assert_has([BaseMaterial3D.TEXTURE_FILTER_NEAREST, BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS],
			material.texture_filter, file)


const WOLF_GLB := "res://assets/voxelgen/enemies/wolf.glb"


func test_instantiate_wolf_is_quadruped_rig() -> void:
	var model: Node3D = _keep(VoxelGenModel.instantiate(WOLF_GLB)) as Node3D
	assert_not_null(model, "the wolf glb should instantiate")
	if model == null:
		return
	assert_eq(String(model.get_meta("rig", "")), VoxelGenModel.RIG_QUADRUPED)
	for battle_name in VoxelGenModel.QUADRUPED_PART_NAMES.values():
		assert_not_null(model.find_child(battle_name, true, false), "missing part %s" % battle_name)
	assert_not_null(model.find_child("Head", true, false), "head -> Head")
	assert_null(model.find_child("RightHandAttach", true, false), "no weapon marker on a creature")


func test_kael_is_humanoid_rig() -> void:
	var model: Node3D = _keep(VoxelGenModel.instantiate(KAEL_GLB)) as Node3D
	assert_not_null(model)
	if model:
		assert_eq(String(model.get_meta("rig", "")), VoxelGenModel.RIG_HUMANOID)


func test_rig_clip_picks_quadruped_clips() -> void:
	var wolf: Node3D = _keep(VoxelGenModel.instantiate(WOLF_GLB)) as Node3D
	var kael: Node3D = _keep(VoxelGenModel.instantiate(KAEL_GLB)) as Node3D
	assert_eq(PoseAnimPlayer.rig_clip(kael, "run"), "run")
	assert_eq(PoseAnimPlayer.rig_clip(wolf, "run"), "quadruped_run")
	assert_eq(PoseAnimPlayer.rig_clip(wolf, "attack_slash"), "quadruped_bite")
	assert_eq(PoseAnimPlayer.rig_clip(wolf, "stance_spell"), "", "no quadruped spell stance")
	for clip in PoseAnimPlayer.QUADRUPED_CLIPS.values():
		assert_true(PoseAnimPlayer.has_clip(clip), "clip file %s should exist" % clip)
	assert_true(PoseAnimPlayer.load_clip("quadruped_bite").get("events", {}).has("hit"),
			"the bite needs a hit event for the rush attack")


func test_wolf_run_moves_the_legs() -> void:
	var wolf: Node3D = _keep(VoxelGenModel.instantiate(WOLF_GLB)) as Node3D
	var player := PoseAnimPlayer.new()
	_keep(player)
	player.bind(wolf)
	var leg: Node3D = wolf.find_child("FrontLeftLeg", true, false) as Node3D
	var rest: Basis = leg.transform.basis
	player.set_clip_data(PoseAnimPlayer.load_clip("quadruped_run"))
	player.apply_at(0.0)
	assert_false(leg.transform.basis.is_equal_approx(rest), "the run clip swings the legs")


func test_model_animator_detects_quadruped() -> void:
	var wolf: Node3D = _keep(VoxelGenModel.instantiate(WOLF_GLB)) as Node3D
	var animator := ModelAnimator.new()
	_keep(animator)
	animator.setup(wolf)
	assert_eq(animator._model_type, ModelAnimator.ModelType.QUADRUPED)


func test_creatures_without_rig_clips_use_tweens() -> void:
	for id in ["bat", "slime", "spider"]:
		var model: Node3D = _keep(VoxelGenModel.instantiate("res://assets/voxelgen/enemies/%s.glb" % id)) as Node3D
		assert_not_null(model)
		if model:
			assert_eq(String(model.get_meta("rig", "")), VoxelGenModel.RIG_CREATURE, id)
			assert_eq(PoseAnimPlayer.rig_clip(model, "attack_slash"), "", "%s has no slash clip" % id)
			assert_eq(PoseAnimPlayer.rig_clip(model, "run"), "", "%s has no run clip" % id)
