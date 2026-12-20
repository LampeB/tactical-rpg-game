extends GutTest
## Unit tests for VoxelGenModel (VoxelGen glb -> battle-ready rig) and for the
## factory loading Kael from the VoxelGen model.

const KAEL_GLB := "res://assets/voxelgen/characters/body_warrior.glb"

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
			assert_true(marker.position.is_equal_approx(Vector3(-0.0074, -0.1551, -0.0004)),
					"marker on grip socket, got %s" % marker.position)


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
