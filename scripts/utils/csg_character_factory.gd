class_name CSGCharacterFactory
## Builds 3D character models at runtime.
## Every model comes from VoxelGen (decision 2026-12-20: only VoxelGen art in
## the game). Priority: model_scene → VoxelGen glb → grey VoxelGen silhouette
## (placeholder until that character or enemy is generated).

## Character ID → VoxelGen model.
const VOXELGEN_CHARACTER_MAP: Dictionary = {
	"warrior": "res://assets/voxelgen/characters/body_warrior.glb",
	"mage": "res://assets/voxelgen/characters/body_female.glb",
	"rogue": "res://assets/voxelgen/characters/body_male.glb",
}

## Enemy ID → VoxelGen model.
const VOXELGEN_ENEMY_MAP: Dictionary = {
	"wolf": "res://assets/voxelgen/enemies/wolf.glb",
	"bandit": "res://assets/voxelgen/enemies/bandit.glb",
	"bat": "res://assets/voxelgen/enemies/bat.glb",
	"dark_mage": "res://assets/voxelgen/enemies/dark_mage.glb",
	"forest_elemental": "res://assets/voxelgen/enemies/forest_elemental.glb",
	"goblin": "res://assets/voxelgen/enemies/goblin.glb",
	"minotaur": "res://assets/voxelgen/enemies/minotaur.glb",
	"orc": "res://assets/voxelgen/enemies/orc.glb",
	"skeleton": "res://assets/voxelgen/enemies/skeleton.glb",
	"slime": "res://assets/voxelgen/enemies/slime.glb",
	"spider": "res://assets/voxelgen/enemies/spider.glb",
	"troll": "res://assets/voxelgen/enemies/troll.glb",
	"wraith": "res://assets/voxelgen/enemies/wraith.glb",
}

## Body used for the grey placeholder silhouette.
const SILHOUETTE_BODY := "res://assets/voxelgen/characters/body_male.glb"
const SILHOUETTE_COLOR := Color(0.42, 0.42, 0.45)
## Height of SILHOUETTE_BODY in metres (VoxelGen export, origin at the feet).
const SILHOUETTE_BODY_HEIGHT := 1.8

## Placeholder silhouette height per enemy id (metres); others use 1.8.
const SILHOUETTE_HEIGHTS: Dictionary = {
	"goblin": 1.2, "minotaur": 2.5, "troll": 2.8, "orc": 2.2,
	"forest_elemental": 2.4, "bat": 1.0, "spider": 1.2, "slime": 1.0,
}


static func create_from_character(char_data: CharacterData) -> Node3D:
	if char_data.model_scene:
		var scene_model: Node3D = char_data.model_scene.instantiate()
		scene_model.scale = Vector3.ONE * char_data.model_scale
		return scene_model
	var voxelgen_path: String = VOXELGEN_CHARACTER_MAP.get(char_data.id, "")
	if not voxelgen_path.is_empty():
		var voxelgen_model: Node3D = VoxelGenModel.instantiate(voxelgen_path)
		if voxelgen_model:
			_add_name_label(voxelgen_model, char_data.display_name, _get_model_top(voxelgen_model) + 0.3)
			return voxelgen_model
		push_warning("VoxelGen model for '%s' failed to load: %s" % [char_data.id, voxelgen_path])
	var silhouette: Node3D = create_silhouette(1.8)
	_add_name_label(silhouette, char_data.display_name, _get_model_top(silhouette) + 0.3)
	return silhouette


static func create_from_enemy(enemy_data: EnemyData) -> Node3D:
	if enemy_data.model_scene:
		var scene_model: Node3D = enemy_data.model_scene.instantiate()
		scene_model.scale = Vector3.ONE * enemy_data.model_scale
		return scene_model
	var voxelgen_path: String = VOXELGEN_ENEMY_MAP.get(enemy_data.id, "")
	if not voxelgen_path.is_empty():
		var voxelgen_model: Node3D = VoxelGenModel.instantiate(voxelgen_path)
		if voxelgen_model:
			voxelgen_model.scale = Vector3.ONE * enemy_data.model_scale
			_add_name_label(voxelgen_model, enemy_data.display_name, _get_model_top(voxelgen_model) + 0.3)
			return voxelgen_model
		push_warning("VoxelGen model for '%s' failed to load: %s" % [enemy_data.id, voxelgen_path])
	# model_scale (troll 1.5, orc 1.3...) multiplies the base height, as before
	var height: float = SILHOUETTE_HEIGHTS.get(enemy_data.id, 1.8) * enemy_data.model_scale
	var silhouette: Node3D = create_silhouette(height)
	_add_name_label(silhouette, enemy_data.display_name, _get_model_top(silhouette) + 0.3)
	return silhouette


## Grey VoxelGen body scaled to `height`, standing in for a model not generated
## yet. It is a full pose rig, so it moves and attacks like the other models.
## Falls back to the CSG humanoid if the body cannot load.
static func create_silhouette(height: float) -> Node3D:
	var model: Node3D = VoxelGenModel.instantiate(SILHOUETTE_BODY)
	if model == null:
		return create_humanoid(SILHOUETTE_COLOR, height)
	var mat := _make_material(SILHOUETTE_COLOR)
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_override = mat
	model.scale = Vector3.ONE * (height / SILHOUETTE_BODY_HEIGHT)
	model.set_meta("silhouette", true)
	return model


## Build a humanoid figure from CSG primitives. Y=0 is at the feet.
static func create_humanoid(color: Color, height: float = 1.8) -> Node3D:
	var root := Node3D.new()
	root.name = "CSGCharacter"

	var scale_factor := height / 1.8
	var mat := _make_material(color)

	# Body (torso)
	var body := CSGBox3D.new()
	body.name = "Body"
	body.size = Vector3(0.6, 0.8, 0.3) * scale_factor
	body.position = Vector3(0, 0.9 * scale_factor, 0)
	body.material = mat
	root.add_child(body)

	# Head
	var head := CSGBox3D.new()
	head.name = "Head"
	head.size = Vector3(0.4, 0.4, 0.4) * scale_factor
	head.position = Vector3(0, 1.5 * scale_factor, 0)
	head.material = mat
	root.add_child(head)

	# Attachment point for helmet
	var helmet_attach := Marker3D.new()
	helmet_attach.name = "HelmetAttach"
	helmet_attach.position = Vector3(0, 0.2 * scale_factor, 0)
	head.add_child(helmet_attach)

	# Arms
	var arm_mat := _make_material(color.darkened(0.15))
	for side in [-1.0, 1.0]:
		var arm := CSGCylinder3D.new()
		arm.name = "LeftArm" if side < 0 else "RightArm"
		arm.radius = 0.1 * scale_factor
		arm.height = 0.7 * scale_factor
		arm.position = Vector3(side * 0.45 * scale_factor, 0.95 * scale_factor, 0)
		arm.material = arm_mat
		root.add_child(arm)

		# Hand attachment
		var hand_attach := Marker3D.new()
		hand_attach.name = "LeftHandAttach" if side < 0 else "RightHandAttach"
		hand_attach.position = Vector3(0, -0.35 * scale_factor, 0)
		arm.add_child(hand_attach)

	# Legs
	var leg_mat := _make_material(color.darkened(0.25))
	for side in [-1.0, 1.0]:
		var leg := CSGCylinder3D.new()
		leg.name = "LeftLeg" if side < 0 else "RightLeg"
		leg.radius = 0.12 * scale_factor
		leg.height = 0.8 * scale_factor
		leg.position = Vector3(side * 0.15 * scale_factor, 0.4 * scale_factor, 0)
		leg.material = leg_mat
		root.add_child(leg)

		# Boot attachment
		var boot_attach := Marker3D.new()
		boot_attach.name = "LeftBootAttach" if side < 0 else "RightBootAttach"
		boot_attach.position = Vector3(0, -0.4 * scale_factor, 0)
		leg.add_child(boot_attach)

	# Equipment overlay attachment points on root
	var chest_attach := Marker3D.new()
	chest_attach.name = "ChestAttach"
	chest_attach.position = Vector3(0, 0.9 * scale_factor, 0)
	root.add_child(chest_attach)

	var legs_attach := Marker3D.new()
	legs_attach.name = "LegsAttach"
	legs_attach.position = Vector3(0, 0.4 * scale_factor, 0)
	root.add_child(legs_attach)

	var neck_attach := Marker3D.new()
	neck_attach.name = "NeckAttach"
	neck_attach.position = Vector3(0, 1.3 * scale_factor, 0)
	root.add_child(neck_attach)

	return root


# --- Private helpers ---

static func _make_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	return mat


static func _add_name_label(root: Node3D, display_name: String, y_offset: float) -> void:
	var label := Label3D.new()
	label.name = "NameLabel"
	label.text = display_name
	label.position = Vector3(0, y_offset, 0)
	label.pixel_size = 0.01
	label.font_size = 32
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.modulate = Color(1, 1, 1, 0.9)
	root.add_child(label)


static func _get_model_top(model: Node3D) -> float:
	## Returns the highest Y point in the model's local space for name label placement.
	## Excludes the model root's own position since labels are children of root.
	var max_y: float = -INF
	for child in model.get_children():
		var child_max := _compute_model_max_y(child)
		max_y = maxf(max_y, child_max)
	if max_y == -INF:
		max_y = 1.0
	return max_y


static func _compute_model_max_y(node: Node3D, parent_y: float = 0.0) -> float:
	## Recursively finds the highest Y coordinate across all meshes/shapes.
	var current_y := parent_y + node.position.y
	var max_y: float = -INF

	for child in node.get_children():
		if child is MeshInstance3D and child.mesh:
			var mesh_y: float = current_y + child.position.y
			var aabb: AABB = child.mesh.get_aabb()
			var top_y: float = mesh_y + aabb.position.y + aabb.size.y
			max_y = maxf(max_y, top_y)
		elif child is CSGShape3D:
			var top_y: float = current_y + child.position.y
			if child is CSGSphere3D:
				top_y += (child as CSGSphere3D).radius
			elif child is CSGBox3D:
				top_y += (child as CSGBox3D).size.y * 0.5
			elif child is CSGCylinder3D:
				top_y += (child as CSGCylinder3D).height * 0.5
			max_y = maxf(max_y, top_y)
		elif child is Node3D:
			var child_max := _compute_model_max_y(child, current_y)
			max_y = maxf(max_y, child_max)

	return max_y
