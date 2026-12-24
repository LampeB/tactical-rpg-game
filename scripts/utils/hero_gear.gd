class_name HeroGear
extends RefCounted
## Shows on a hero's model what their backpack holds: a VoxelGen weapon in each
## hand, and the Skeletal Arm on the back with its own weapon. Used by the camp, the
## departure map, the hub, the dungeon and the fights, so a hero looks the same
## everywhere (docs/characters-and-party.md, "Items on the model").

const _WEAPONS := "res://assets/voxelgen/weapons/%s.glb"
const _BONE_ARM := "res://assets/voxelgen/characters/skeletal_arm.glb"

## Model per weapon family: the item id without its rarity. Families not listed
## use the model of their category.
const _FAMILY_MODELS := {
	"rapier": "rapier", "katana": "katana", "windblade": "katana",
	"scimitar": "scimitar", "falchion": "scimitar",
	"claymore": "claymore", "flamberge": "claymore", "vorpal_blade": "claymore",
	"kukri": "kukri", "kris": "kukri", "dagger_snake_fang": "kukri", "frozen_fang": "kukri",
	"war_hammer": "hammer", "maul": "hammer", "frostmallet": "hammer", "worldsplitter": "hammer",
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
const _UPRIGHT := &"upright"  ## meta of a bone fist's grip: the basis that undoes the arm's pose
const _MAX_BONE_ARMS := 2
const _BACK_FALLBACK := Vector3(-0.11, 0.25, -0.09)
## Directions of the bone arm in the hero's chest, right side: upper arm, forearm,
## and the weapon in its fist. The arm is modelled hanging, 15 degrees out.
const _BONE_HANGING := Vector3(-0.2588, -0.9659, 0)
const _BONE_UPPER := Vector3(-0.72, 0.52, -0.46)
const _BONE_FOREARM := Vector3(-0.12, 0.25, 0.96)
const _BONE_WEAPON := Vector3(-0.15, 0.95, 0.2)


## Dresses the model with the items of the backpack, instead of those shown before.
## `inventory` may be null: nothing is shown.
static func show_items(model: Node3D, inventory: GridInventory) -> void:
	_clear(model)
	var right: Node3D = PoseAnimPlayer.add_hand_attach(model)
	var left: Node3D = PoseAnimPlayer.add_hand_attach(model, "Left")
	if inventory == null or right == null or left == null:
		return
	var gear: Array[Node3D] = []
	var free_hands: Array[Node3D] = [right, left]
	for i in range(mini(_count_bone_arms(inventory), _MAX_BONE_ARMS)):
		var arm: Node3D = _add_bone_arm(model, i == 1)
		if arm:
			gear.append(arm)
			free_hands.append(arm.find_child("Grip", true, false) as Node3D)
	var weapons: Array[ItemData] = _get_weapons(inventory)
	for item in weapons:
		if free_hands.is_empty():
			break
		var hand: Node3D = left if item.category in _LEFT_FIRST and left in free_hands \
			else free_hands[0]
		var model_name: String = get_model_name(item)
		var weapon: Node3D = make_weapon(model_name)
		if weapon == null:
			continue
		free_hands.erase(hand)
		if item.hand_slots_required > 1 and not free_hands.is_empty():
			free_hands.erase(free_hands[0])
		if item.category == Enums.EquipmentCategory.SHIELD:
			_turn_shield(weapon, hand, hand == left)
		hand.add_child(weapon)
		gear.append(weapon)
		if hand == right:
			model.set_meta(HOLD_RIGHT, _BENDS.get(model_name, _BEND))
		elif hand == left:
			model.set_meta(HOLD_LEFT, _BENDS.get(model_name, _BEND))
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
## would light the same weapon in another hand.
static func _own_materials(gear: Node3D) -> void:
	for mesh: MeshInstance3D in gear.find_children("*", "MeshInstance3D", true, false):
		for i in range(mesh.mesh.get_surface_count()):
			mesh.set_surface_override_material(i, mesh.mesh.surface_get_material(i).duplicate())


static func _clear(model: Node3D) -> void:
	for node in model.get_meta(_GEAR, []):
		if is_instance_valid(node):
			node.get_parent().remove_child(node)
			node.queue_free()
	for meta in [_GEAR, HOLD_RIGHT, HOLD_LEFT]:
		if model.has_meta(meta):
			model.remove_meta(meta)


## Two-handed weapons first: they need the hero's own hands.
static func _get_weapons(inventory: GridInventory) -> Array[ItemData]:
	var big: Array[ItemData] = []
	var small: Array[ItemData] = []
	for placed in inventory.get_all_placed_items():
		if placed.item_data.item_type != Enums.ItemType.ACTIVE_TOOL:
			continue
		if placed.item_data.hand_slots_required > 1:
			big.append(placed.item_data)
		else:
			small.append(placed.item_data)
	big.append_array(small)
	return big


## Every item that gives a hand is a Skeletal Arm, whatever its rarity.
static func _count_bone_arms(inventory: GridInventory) -> int:
	var count: int = 0
	for placed in inventory.get_all_placed_items():
		count += placed.item_data.bonus_hand_slots
	return count


## An arm of bones behind the shoulder, raised over it, with a "Grip" in its fist.
static func _add_bone_arm(model: Node3D, on_left: bool) -> Node3D:
	var chest: Node3D = model.find_child("Chest", true, false) as Node3D
	var scene: PackedScene = load(_BONE_ARM) as PackedScene
	if chest == null or scene == null:
		return null
	var arm: Node3D = scene.instantiate()
	arm.name = "SkeletalArm"
	_own_materials(arm)
	var mirror := Vector3(-1, 1, 1) if on_left else Vector3.ONE
	var shoulder: Node3D = arm.find_child("bone_arm", true, false)
	var forearm: Node3D = arm.find_child("bone_forearm", true, false)
	var hand: Node3D = arm.find_child("bone_hand", true, false)
	arm.position = _find_socket(chest, "back_shoulder", _BACK_FALLBACK) * mirror
	shoulder.position = Vector3.ZERO
	var upper: Basis = _aim(_BONE_UPPER * mirror, Vector3.UP)
	shoulder.basis = upper
	var lower: Basis = _aim(_BONE_FOREARM * mirror, _BONE_WEAPON * mirror)
	forearm.basis = upper.inverse() * lower
	var grip := Marker3D.new()
	grip.name = "Grip"
	grip.position = _find_socket(hand, "grip", Vector3.ZERO)
	grip.rotation_degrees = PoseAnimPlayer.HAND_GRIP_ROTATION
	grip.set_meta(_UPRIGHT, (lower * grip.basis).inverse())
	hand.add_child(grip)
	chest.add_child(arm)
	return arm


## The rotation that takes a hanging bone to `along`, and its fist's grip towards `grip`.
static func _aim(along: Vector3, grip: Vector3) -> Basis:
	var from := Basis(_BONE_HANGING, Vector3.BACK, _BONE_HANGING.cross(Vector3.BACK))
	var x: Vector3 = along.normalized()
	var y: Vector3 = (grip - x * grip.dot(x)).normalized()
	return Basis(x, y, x.cross(y)) * from.transposed()


## A shield stands along the forearm (upright in a bone fist), facing away from the body.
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
