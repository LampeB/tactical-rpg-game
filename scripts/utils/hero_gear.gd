class_name HeroGear
extends RefCounted
## Shows on a hero's model what their backpack holds: the armour, a VoxelGen weapon in
## each hand, and the Plant Arm (on the back with its own weapon for a hero who commands
## plants, wound around the arm for the others). Used by the camp, the departure map,
## the hub, the dungeon and the fights, so a hero looks the same everywhere
## (docs/characters-and-party.md, "Items on the model").

const _WEAPONS := "res://assets/voxelgen/weapons/%s.glb"
const _PLANT_ARM := "res://assets/voxelgen/characters/plant_arm.glb"
## Made for one body: the hero's model name and, for armour, the material.
const _VINES := "res://assets/voxelgen/armor/vines_%s.glb"
const _ARMOR := "res://assets/voxelgen/armor/armor_%s_%s.glb"

## Model per weapon family: the item id without its rarity. Families not listed
## use the model of their category.
const _FAMILY_MODELS := {
	"rapier": "rapier", "katana": "katana", "windblade": "katana",
	"scimitar": "scimitar", "falchion": "scimitar",
	"claymore": "claymore", "flamberge": "claymore", "vorpal_blade": "claymore",
	"kukri": "kukri", "kris": "kukri", "dagger_snake_fang": "kukri", "frozen_fang": "kukri",
	"war_hammer": "hammer", "maul": "hammer", "frostmallet": "hammer", "worldsplitter": "hammer",
	"skullcracker": "hammer",
	"flail": "flail", "morning_star": "flail",
	"great_axe": "great_axe", "infernal_cleaver": "great_axe",
	"halberd": "halberd", "vampiric_halberd": "halberd", "harvesters_scythe": "scythe",
	"longbow": "longbow", "greatbow": "longbow", "hawkeye": "longbow", "crossbow": "crossbow",
	"wand": "wand", "rod": "wand", "scepter": "wand", "ember_wand": "wand", "grimoire": "grimoire",
	"buckler": "round_shield", "round_shield": "round_shield", "spellward": "round_shield",
	"tower_shield": "tower_shield", "pavise": "tower_shield", "aegis_of_the_eternal": "tower_shield",
}
const _CATEGORY_MODELS := {
	Enums.EquipmentCategory.SWORD: "sword",
	Enums.EquipmentCategory.MACE: "mace",
	Enums.EquipmentCategory.BOW: "bow",
	Enums.EquipmentCategory.STAFF: "staff",
	Enums.EquipmentCategory.DAGGER: "dagger",
	Enums.EquipmentCategory.SHIELD: "shield",
	Enums.EquipmentCategory.AXE: "axe",
}
const _ARMOR_MATERIALS: Array[String] = ["cloth", "leather", "chain", "plate"]
## Material of the armours that have a name of their own.
const _NAMED_ARMOR := {"shadow_mantle": "cloth", "boneweaver_gauntlets": "leather",
	"ironhide_greaves": "leather", "crown_of_the_undying": "plate"}
## Armour slot -> prefix of its parts in the models ("chest_upper_arm_l"...).
const _ARMOR_PIECES := {
	Enums.EquipmentCategory.HELMET: "helmet",
	Enums.EquipmentCategory.CHESTPLATE: "chest",
	Enums.EquipmentCategory.GLOVES: "gloves",
	Enums.EquipmentCategory.LEGS: "legs",
	Enums.EquipmentCategory.BOOTS: "boots",
}
## Held in the left hand when it is free: the bow clips draw with the right one.
const _LEFT_FIRST: Array[Enums.EquipmentCategory] = [
	Enums.EquipmentCategory.BOW, Enums.EquipmentCategory.SHIELD]

## How far the elbow bends at rest, in radians: the fist holds a shaft across the
## forearm, so a long weapon only stands upright with the forearm level.
const _BENDS := {"staff": -1.4, "halberd": -1.4, "scythe": -1.4, "hammer": -1.25, "great_axe": -1.25,
	"bow": -1.3, "longbow": -1.3, "crossbow": -1.45, "grimoire": -1.2,
	"shield": -0.3, "round_shield": -0.3, "tower_shield": -0.2}
const _BEND := -0.7
## Metas read by ModelAnimator.
const HOLD_RIGHT := &"hold_right"
const HOLD_LEFT := &"hold_left"

const _GEAR := &"hero_gear"  ## meta: the nodes added by the last show_items()
const _UPRIGHT := &"upright"  ## meta of a plant fist's grip: the basis that undoes the arm's pose
const _MAX_PLANT_ARMS := 2
const _BACK_FALLBACK := Vector3(-0.11, 0.25, -0.09)
## The plant arm is modelled hanging, 15 degrees out.
const _PLANT_HANGING := Vector3(-0.2588, -0.9659, 0)
## Directions of its three segments in the hero's chest, right side: out of the back, up, then
## over to the front, well away from the hero's own hand; and the weapon in its fist.
const _PLANT_POSE: Array[Vector3] = [
	Vector3(-0.62, 0.35, -0.7), Vector3(-0.4, 0.9, -0.1), Vector3(-0.32, -0.15, 0.93)]
const _PLANT_PASSES := 12  ## Tries to bring the fist of the second plant arm on the handle.
const _PLANT_WEAPON := Vector3(-0.3, 0.9, 0.3)


## Dresses the model with the items of the backpack, instead of those shown before.
## `inventory` may be null: nothing is shown.
static func show_items(model: Node3D, inventory: GridInventory) -> void:
	_clear(model)
	_make_room(model, inventory)
	var right: Node3D = PoseAnimPlayer.add_hand_attach(model)
	var left: Node3D = PoseAnimPlayer.add_hand_attach(model, "Left")
	if inventory == null or right == null or left == null:
		return
	var gear: Array[Node3D] = _add_armor(model, inventory)
	var free_hands: Array[Node3D] = [right, left]
	var plant_arms: int = mini(inventory.count_plant_arms(), _MAX_PLANT_ARMS)
	if inventory.commands_plants:
		for i in range(plant_arms):
			var arm: Node3D = _add_plant_arm(model, i == 1)
			if arm:
				gear.append(arm)
				free_hands.append(arm.find_child("Grip", true, false) as Node3D)
	var vine_sides: Array[String] = []
	var held: Dictionary[GridInventory.PlacedItem, int] = inventory.get_held_items()
	for placed in _sort_weapons(held):
		if free_hands.is_empty():
			break
		var item: ItemData = placed.item_data
		var hand: Node3D = left if item.category in _LEFT_FIRST and left in free_hands \
			else free_hands[0]
		var model_name: String = get_model_name(item)
		var weapon: Node3D = make_weapon(model_name)
		if weapon == null:
			continue
		free_hands.erase(hand)
		var other: Node3D = null
		if held[placed] > 1 and not free_hands.is_empty():
			other = free_hands.pop_front()
		if item.category == Enums.EquipmentCategory.SHIELD:
			_turn_shield(weapon, hand, hand == left)
		hand.add_child(weapon)
		gear.append(weapon)
		if other != null:
			_add_other_hand(model, weapon, hand, other, gear)
		if hand == right:
			model.set_meta(HOLD_RIGHT, _BENDS.get(model_name, _BEND))
		elif hand == left:
			model.set_meta(HOLD_LEFT, _BENDS.get(model_name, _BEND))
		if held[placed] < item.hand_slots_required:
			vine_sides.append("l" if hand == left else "r")
	if not inventory.commands_plants:
		gear.append_array(_add_vines(model, vine_sides, plant_arms))
	model.set_meta(_GEAR, gear)


## Holds the weapons up on a model without a ModelAnimator (the departure map's pawn).
static func bend_elbows(model: Node3D) -> void:
	for side in [["LeftForearm", HOLD_LEFT], ["RightForearm", HOLD_RIGHT]]:
		var forearm: Node3D = model.find_child(side[0], true, false) as Node3D
		if forearm:
			forearm.rotation.x = float(model.get_meta(side[1], 0.0))


## The model of a weapon item, by file name.
static func get_model_name(item: ItemData) -> String:
	var family: String = item.id
	for rarity in Enums.Rarity.keys():
		family = family.trim_suffix("_" + String(rarity).to_lower())
	return _FAMILY_MODELS.get(family, _CATEGORY_MODELS.get(item.category, "sword"))


## A weapon with its grip at the origin, blade up. Null when the model is missing.
static func make_weapon(model_name: String) -> Node3D:
	var scene: PackedScene = load(_WEAPONS % model_name) as PackedScene
	if scene == null:
		push_warning("[HeroGear] Missing weapon model: %s" % model_name)
		return null
	var held := Node3D.new()
	held.name = "HeldWeapon"
	var weapon: Node3D = scene.instantiate()
	_own_materials(weapon)
	held.add_child(weapon)
	weapon.position = -_find_socket(weapon, "grip", Vector3.ZERO)
	return held


## Instances of a .glb share their materials: without a copy, the glow of a fighter
## would light the same weapon in another hand. The copies carry the surfaces (metal, cloth...).
static func _own_materials(gear: Node3D) -> void:
	var copies: Dictionary[Material, Material] = {}
	for mesh: MeshInstance3D in gear.find_children("*", "MeshInstance3D", true, false):
		mesh.layers |= VoxelSurfaces.BODY_LAYER
		for i in range(mesh.mesh.get_surface_count()):
			var shared: Material = mesh.mesh.surface_get_material(i)
			if not copies.has(shared):
				copies[shared] = VoxelSurfaces.get_material(shared).duplicate()
			mesh.set_surface_override_material(i, copies[shared])


## The armour pieces of the backpack, over the hero's clothes.
static func _add_armor(model: Node3D, inventory: GridInventory) -> Array[Node3D]:
	var gear: Array[Node3D] = []
	for placed in inventory.get_all_placed_items():
		var item: ItemData = placed.item_data
		if item.item_type != Enums.ItemType.PASSIVE_GEAR or not _ARMOR_PIECES.has(item.armor_slot):
			continue
		var material: String = get_armor_material(item)
		if not material.is_empty():
			gear.append_array(_wear(model, _ARMOR % [_get_body(model), material],
				_ARMOR_PIECES[item.armor_slot]))
	return gear


## The legs of an armour take the place of a skirt.
static func _make_room(model: Node3D, inventory: GridInventory) -> void:
	var legs: bool = false
	if inventory != null:
		for placed in inventory.get_all_placed_items():
			var item: ItemData = placed.item_data
			legs = legs or (item.item_type == Enums.ItemType.PASSIVE_GEAR \
				and item.armor_slot == Enums.EquipmentCategory.LEGS and not get_armor_material(item).is_empty())
	LoosePieces.set_shown(model, "loose_skirt", not legs)


## Vines around the arms that hold a big weapon in one hand, then around the free ones
## for the Plant Arms that help with nothing yet.
static func _add_vines(model: Node3D, sides: Array[String], plant_arms: int) -> Array[Node3D]:
	for side: String in ["r", "l"]:
		if sides.size() < plant_arms and not side in sides:
			sides.append(side)
	var gear: Array[Node3D] = []
	for side in sides:
		gear.append_array(_wear(model, _VINES % _get_body(model), "vines", "_" + side))
	return gear


## "cloth", "leather", "chain" or "plate"; "" for an armour of no known material.
static func get_armor_material(item: ItemData) -> String:
	for material in _ARMOR_MATERIALS:
		if item.id.begins_with(material + "_"):
			return material
	return _NAMED_ARMOR.get(item.id, "")


## "warrior" for the model hero_warrior.glb; "" for a model that is not a hero's.
static func _get_body(model: Node3D) -> String:
	var asset: String = model.get_meta(VoxelGenModel.META_ASSET, "")
	return asset.trim_prefix("hero_") if asset.begins_with("hero_") else ""


## Hangs the parts `<piece>_<body part>` of a worn model on the hero's own parts, whose
## pivots they share; `side` keeps those of one arm. Nothing on a body it is not made for.
static func _wear(model: Node3D, path: String, piece: String, side: String = "") -> Array[Node3D]:
	var worn: Array[Node3D] = []
	if not ResourceLoader.exists(path):
		if not _get_body(model).is_empty():
			push_warning("[HeroGear] Missing worn model: %s" % path)
		return worn
	var source: Node3D = (load(path) as PackedScene).instantiate()
	_own_materials(source)
	for part: Node3D in source.find_children(piece + "_*", "Node3D", true, false):
		if not String(part.name).ends_with(side):
			continue
		var covered: String = String(part.name).trim_prefix(piece + "_")
		var limb: Node3D = model.find_child(VoxelGenModel.PART_NAMES.get(covered, covered), true, false)
		if limb == null:
			continue
		part.owner = null
		part.get_parent().remove_child(part)
		part.transform = Transform3D.IDENTITY
		limb.add_child(part)
		worn.append(part)
	source.free()
	return worn


static func _clear(model: Node3D) -> void:
	for node in model.get_meta(_GEAR, []):
		if is_instance_valid(node):
			node.get_parent().remove_child(node)
			node.queue_free()
	for meta in [_GEAR, HOLD_RIGHT, HOLD_LEFT]:
		if model.has_meta(meta):
			model.remove_meta(meta)


## Two-handed weapons first: they need the hero's own hands.
static func _sort_weapons(held: Dictionary[GridInventory.PlacedItem, int]) -> Array[GridInventory.PlacedItem]:
	var big: Array[GridInventory.PlacedItem] = []
	var small: Array[GridInventory.PlacedItem] = []
	for placed in held:
		if placed.item_data.hand_slots_required > 1:
			big.append(placed)
		else:
			small.append(placed)
	big.append_array(small)
	return big


## Closes the hand `other` on a two-handed weapon that `hand` holds: the hero's own arm
## follows it in every move, a plant arm is posed once.
static func _add_other_hand(model: Node3D, weapon: Node3D, hand: Node3D, other: Node3D,
		gear: Array[Node3D]) -> void:
	var off_grip: Vector3 = _find_socket(weapon, "off_grip", Vector3.INF)
	if not off_grip.is_finite():
		push_warning("[HeroGear] No place for a second hand on %s" % weapon.get_child(0).name)
		return
	off_grip = (weapon.get_child(0) as Node3D).transform * off_grip
	if hand.name == "Grip" and other.name == "Grip":
		var held: Transform3D = _get_transform_in_chest(weapon)
		_reach_with_plant_arm(other, held * off_grip, held.basis.y)
	elif hand.name != "Grip" and other.name != "Grip":
		var side: String = String(hand.name).trim_suffix("HandAttach")
		var grip: TwoHandGrip = TwoHandGrip.create(model, side, weapon, off_grip)
		if grip != null:
			gear.append(grip)


## An arm of vines out of the back, arched over the hero's side, with a "Grip" in its fist.
static func _add_plant_arm(model: Node3D, on_left: bool) -> Node3D:
	var chest: Node3D = model.find_child("Chest", true, false) as Node3D
	var scene: PackedScene = load(_PLANT_ARM) as PackedScene
	if chest == null or scene == null:
		return null
	var arm: Node3D = scene.instantiate()
	arm.name = "PlantArm"
	_own_materials(arm)
	var mirror := Vector3(-1, 1, 1) if on_left else Vector3.ONE
	arm.position = _find_socket(chest, "back_shoulder", _BACK_FALLBACK) * mirror
	var segments: Array[Node3D] = _get_plant_segments(arm.find_child("plant_hand", true, false))
	segments[0].position = Vector3.ZERO
	var grip := Marker3D.new()
	grip.name = "Grip"
	grip.position = _find_socket(segments[3], "grip", Vector3.ZERO)
	grip.rotation_degrees = PoseAnimPlayer.HAND_GRIP_ROTATION
	segments[3].add_child(grip)
	chest.add_child(arm)
	var ways: Array[Vector3] = []
	for way in _PLANT_POSE:
		ways.append(way * mirror)
	_pose_plant_arm(segments, ways, _PLANT_WEAPON * mirror)
	return arm


## The segments of a plant arm, from the back to the fist `hand`.
static func _get_plant_segments(hand: Node3D) -> Array[Node3D]:
	var segments: Array[Node3D] = [hand]
	while segments[0].name != "plant_shoulder":
		segments.push_front(segments[0].get_parent())
	return segments


## Points the three segments along `ways` and the fist's grip towards `weapon`.
static func _pose_plant_arm(segments: Array[Node3D], ways: Array[Vector3], weapon: Vector3) -> void:
	var parent := Basis.IDENTITY
	for i in range(3):
		var turned: Basis = _aim(ways[i], weapon if i == 2 else Vector3.UP)
		segments[i].basis = parent.inverse() * turned
		parent = turned
	var grip: Node3D = segments[3].get_node("Grip")
	grip.set_meta(_UPRIGHT, (parent * grip.basis).inverse())


## Bends the plant arm of this grip so that its fist holds `point` of a handle along
## `handle`, both in the hero's chest.
static func _reach_with_plant_arm(grip: Node3D, point: Vector3, handle: Vector3) -> void:
	var segments: Array[Node3D] = _get_plant_segments(grip.get_parent())
	var root: Vector3 = _get_transform_in_chest(segments[0]).origin
	var joints: Array[Vector3] = []
	for segment in segments:
		joints.append(_get_transform_in_chest(segment).origin)
	var lengths: Array[float] = []
	for i in range(3):
		lengths.append(joints[i].distance_to(joints[i + 1]))
	for _pass in range(_PLANT_PASSES):
		# from the fist back to the shoulder, then from the shoulder out again
		joints[3] = point - (_get_transform_in_chest(grip).origin - _get_transform_in_chest(segments[3]).origin)
		for i in range(2, -1, -1):
			joints[i] = joints[i + 1] + (joints[i] - joints[i + 1]).normalized() * lengths[i]
		joints[0] = root
		for i in range(3):
			joints[i + 1] = joints[i] + (joints[i + 1] - joints[i]).normalized() * lengths[i]
		_pose_plant_arm(segments, [joints[1] - joints[0], joints[2] - joints[1], joints[3] - joints[2]], handle)


## Place of a node below the chest, in the space of the chest (the model may be out of the tree).
static func _get_transform_in_chest(node: Node3D) -> Transform3D:
	var at := Transform3D.IDENTITY
	while node != null and node.name != "Chest":
		at = node.transform * at
		node = node.get_parent() as Node3D
	return at


## The rotation that takes a hanging bone to `along`, and its fist's grip towards `grip`.
static func _aim(along: Vector3, grip: Vector3) -> Basis:
	var from := Basis(_PLANT_HANGING, Vector3.BACK, _PLANT_HANGING.cross(Vector3.BACK))
	var x: Vector3 = along.normalized()
	var y: Vector3 = (grip - x * grip.dot(x)).normalized()
	return Basis(x, y, x.cross(y)) * from.transposed()


## A shield stands along the forearm (upright in a plant fist), facing away from the body.
static func _turn_shield(weapon: Node3D, hand: Node3D, on_left: bool) -> void:
	var outward := Basis(Vector3.UP, PI / 2.0 if on_left else -PI / 2.0)
	weapon.basis = hand.get_meta(_UPRIGHT, hand.basis.inverse()) * outward


## Position of a VoxelGen socket on the node or below it.
static func _find_socket(node: Node3D, socket: String, fallback: Vector3) -> Vector3:
	for candidate in [node] + node.find_children("*", "Node3D", true, false):
		var found: Variant = PoseAnimPlayer.get_socket(candidate, socket)
		if found is Dictionary:
			var at: Array = found["pos"]
			return Vector3(at[0], at[1], at[2])
	return fallback
