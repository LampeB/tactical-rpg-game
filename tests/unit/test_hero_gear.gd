extends GutTest
## HeroGear: the items of a backpack shown on the hero's model, the Plant Arm
## and the weapon in its hand (docs/characters-and-party.md).

const HEROES: Array[String] = ["warrior", "mage", "rogue"]

var _model: Node3D


func before_each() -> void:
	GameManager.new_game()
	_model = CSGCharacterFactory.create_from_character(GameManager.party.roster["warrior"])
	add_child_autofree(_model)


## A backpack holding the items in this order, wherever they fit on a real grid.
func _pack(ids: Array, commands_plants: bool = false) -> GridInventory:
	var inventory := GridInventory.new(GameManager.party.roster["warrior"].grid_template)
	inventory.commands_plants = commands_plants
	for id in ids:
		var placed := GridInventory.PlacedItem.new()
		placed.item_data = ItemDatabase.get_item(id)
		assert_not_null(placed.item_data, "%s should exist" % id)
		inventory.placed_items.append(placed)
	return inventory


func _held_by(marker: String) -> Node:
	var hand: Node = _model.find_child(marker, true, false)
	return hand.get_node_or_null("HeldWeapon") if hand else null


func _plant_grip() -> Node:
	return _model.find_child("Grip", true, false)


func test_every_hero_has_two_fists_and_a_place_for_the_arm() -> void:
	for id in HEROES:
		var hero: Node3D = autofree(CSGCharacterFactory.create_from_character(GameManager.party.roster[id]))
		for side in ["Right", "Left"]:
			var hand: Node = hero.find_child(side + "Hand", true, false)
			assert_not_null(PoseAnimPlayer.get_socket(hand, "grip"), "%s: %s fist" % [id, side])
		assert_not_null(PoseAnimPlayer.get_socket(hero.find_child("Chest", true, false), "back_shoulder"), id)


func test_every_weapon_has_a_model() -> void:
	var count: int = 0
	for item: ItemData in ItemDatabase.get_all_items():
		if item.item_type != Enums.ItemType.ACTIVE_TOOL:
			continue
		var weapon: Node3D = HeroGear.make_weapon(HeroGear.get_model_name(item))
		assert_not_null(weapon, "%s has no model" % item.id)
		if weapon:
			weapon.free()
		count += 1
	assert_gt(count, 100)


func test_weapon_model_ignores_the_rarity() -> void:
	for id in ["katana_common", "katana_unique"]:
		assert_eq(HeroGear.get_model_name(ItemDatabase.get_item(id)), "katana")
	assert_eq(HeroGear.get_model_name(ItemDatabase.get_item("sword_common")), "sword")


func test_empty_backpack_shows_nothing() -> void:
	HeroGear.show_items(_model, _pack([]))
	assert_null(_held_by("RightHandAttach"))
	assert_null(_plant_grip())
	HeroGear.show_items(_model, null)
	assert_null(_held_by("RightHandAttach"))


func test_weapons_fill_the_right_hand_then_the_left() -> void:
	HeroGear.show_items(_model, _pack(["sword_common"]))
	assert_not_null(_held_by("RightHandAttach"))
	assert_null(_held_by("LeftHandAttach"))
	HeroGear.show_items(_model, _pack(["sword_common", "mace_common"]))
	assert_not_null(_held_by("LeftHandAttach"))


func test_shield_and_bow_go_in_the_left_hand() -> void:
	for id in ["shield_common", "shortbow_common"]:
		HeroGear.show_items(_model, _pack([id]))
		assert_not_null(_held_by("LeftHandAttach"), id)
		assert_null(_held_by("RightHandAttach"), id)


func test_plant_arm_shows_and_holds_the_third_weapon() -> void:
	HeroGear.show_items(_model, _pack(["plant_arm_common", "sword_common", "mace_common"], true))
	assert_not_null(_plant_grip(), "the arm shows as soon as it is in the backpack")
	assert_null(_plant_grip().get_node_or_null("HeldWeapon"), "two weapons: the plant hand is free")
	HeroGear.show_items(_model, _pack(["plant_arm_common", "sword_common", "mace_common", "dagger_common"], true))
	assert_not_null(_plant_grip().get_node_or_null("HeldWeapon"))


func test_two_handed_weapon_leaves_the_next_one_to_the_plant_hand() -> void:
	var claymore: ItemData = ItemDatabase.get_item("claymore_common")
	assert_eq(claymore.hand_slots_required, 2)
	HeroGear.show_items(_model, _pack(["dagger_common", "claymore_common", "plant_arm_common"], true))
	assert_not_null(_held_by("RightHandAttach"))
	assert_null(_held_by("LeftHandAttach"), "the claymore takes both hands")
	assert_not_null(_plant_grip().get_node_or_null("HeldWeapon"))


func test_every_plant_arm_item_shows_the_arm() -> void:
	var count: int = 0
	for item: ItemData in ItemDatabase.get_all_items():
		if item.bonus_hand_slots > 0:
			HeroGear.show_items(_model, _pack([item.id], true))
			assert_not_null(_plant_grip(), item.id)
			count += 1
	assert_eq(count, 6)


func test_items_taken_out_leave_the_model() -> void:
	HeroGear.show_items(_model, _pack(["plant_arm_common", "sword_common"], true))
	HeroGear.show_items(_model, _pack([]))
	assert_null(_held_by("RightHandAttach"))
	assert_null(_plant_grip())
	assert_false(_model.has_meta(HeroGear.HOLD_RIGHT))


func test_camp_hero_follows_the_backpack() -> void:
	GameManager.party.grid_inventories["warrior"] = _pack([])
	var hero: Node3D = load("res://scenes/ui/camp/camp_hero.gd").new()
	add_child_autofree(hero)
	hero.setup(GameManager.party.roster["warrior"], 0.0, 0.0)
	var hand: Node = hero.find_child("RightHandAttach", true, false)
	assert_null(hand.get_node_or_null("HeldWeapon"))
	GameManager.party.grid_inventories["warrior"] = _pack(["sword_common"])
	EventBus.inventory_changed.emit("mage")
	assert_null(hand.get_node_or_null("HeldWeapon"), "another hero's backpack")
	EventBus.inventory_changed.emit("warrior")
	assert_not_null(hand.get_node_or_null("HeldWeapon"))


func test_party_in_the_dungeon_follows_the_backpack() -> void:
	for id in HEROES:
		GameManager.party.grid_inventories[id] = _pack([])
	var player: Node3D = load("res://scenes/dungeon_world/dungeon_player.gd").new()
	add_child_autofree(player)
	GameManager.party.grid_inventories["mage"] = _pack(["staff_common"])
	EventBus.inventory_changed.emit("")
	assert_eq(player.find_children("HeldWeapon", "", true, false).size(), 1)
	player.refresh_visuals()
	await get_tree().process_frame
	assert_eq(player.find_children("HeldWeapon", "", true, false).size(), 1, "kept when the party is rebuilt")


func test_two_plant_arms_at_most_one_per_side() -> void:
	HeroGear.show_items(_model, _pack(["plant_arm_common", "plant_arm_common", "plant_arm_common"], true))
	var grips: Array[Node] = _model.find_children("Grip", "", true, false)
	assert_eq(grips.size(), 2)
	var chest: Node3D = _model.find_child("Chest", true, false)
	var first: Vector3 = chest.global_transform.affine_inverse() * (grips[0] as Node3D).global_position
	var second: Vector3 = chest.global_transform.affine_inverse() * (grips[1] as Node3D).global_position
	assert_lt(first.x * second.x, 0.0, "one arm on each side")
	for shoulder: Node3D in _model.find_children("plant_shoulder", "", true, false):
		var at: Vector3 = chest.global_transform.affine_inverse() * shoulder.global_position
		assert_lt(at.length(), 0.45, "the arm grows out of the back")


func test_weapon_without_a_free_hand_is_not_shown() -> void:
	HeroGear.show_items(_model, _pack(["sword_common", "mace_common", "dagger_common"]))
	assert_eq(_model.find_children("HeldWeapon", "", true, false).size(), 2)


func test_two_handed_bow_takes_both_hands() -> void:
	assert_eq(ItemDatabase.get_item("shortbow_common").hand_slots_required, 2)
	HeroGear.show_items(_model, _pack(["shortbow_common", "dagger_common"]))
	assert_not_null(_held_by("LeftHandAttach"))
	assert_null(_held_by("RightHandAttach"))


func test_same_weapon_in_two_hands_glows_apart() -> void:
	HeroGear.show_items(_model, _pack(["sword_common", "sword_common"]))
	var blades: Array[Node] = []
	for hand in ["RightHandAttach", "LeftHandAttach"]:
		blades.append(_held_by(hand).find_children("*", "MeshInstance3D", true, false)[0])
	assert_ne((blades[0] as MeshInstance3D).get_active_material(0),
		(blades[1] as MeshInstance3D).get_active_material(0))


func test_elbow_bends_only_to_hold_something() -> void:
	var animator := ModelAnimator.new()
	add_child_autofree(animator)
	animator.setup(_model)
	var forearm: Node3D = _model.find_child("RightForearm", true, false)
	animator._process(1.0)
	assert_almost_eq(forearm.rotation.x, 0.0, 0.01, "empty hand")
	HeroGear.show_items(_model, _pack(["staff_common"]))
	animator._process(1.0)
	assert_almost_eq(forearm.rotation.x, -1.4, 0.05, "staff")


func _make_fighter(ids: Array) -> Node3D:
	var hero: CharacterData = GameManager.party.roster["mage"]
	var sprite: Node3D = load("res://scenes/battle/ui/battle_sprite.tscn").instantiate()
	add_child_autofree(sprite)
	sprite.setup(CombatEntity.from_character(hero, _pack(ids), {}))
	sprite._animator._process(1.0)
	return sprite


func test_stance_starts_from_the_bent_elbow() -> void:
	var sprite: Node3D = _make_fighter(["staff_common"])
	var forearm: Node3D = sprite.find_child("RightForearm", true, false)
	var before: Quaternion = forearm.quaternion
	assert_gt(before.get_angle(), 1.0, "the staff is held up")
	sprite.set_stance(sprite.Stance.SPELL)
	assert_lt(before.angle_to(forearm.quaternion), 0.05, "no jump when the pose starts")


func test_defending_from_the_menu_keeps_the_weapon_up() -> void:
	var sprite: Node3D = _make_fighter(["staff_common"])
	var forearm: Node3D = sprite.find_child("RightForearm", true, false)
	sprite.set_stance(sprite.Stance.GUARD)
	sprite._pose_player._process(0.5)
	var guard: float = forearm.rotation.x
	assert_lt(guard, -0.5, "bent in the guard stance")
	sprite.play_defend_animation()
	assert_almost_eq(forearm.rotation.x, guard, 0.05, "the weapon does not drop")
	await sprite.animation_finished
	await get_tree().process_frame


func test_leaving_a_stance_keeps_the_weapon_up() -> void:
	var sprite: Node3D = _make_fighter(["staff_common"])
	var forearm: Node3D = sprite.find_child("RightForearm", true, false)
	sprite.set_stance(sprite.Stance.SPELL)
	sprite._pose_player._process(0.5)
	var bent: float = forearm.rotation.x
	sprite.set_stance(sprite.Stance.NEUTRAL)
	sprite._animator._process(0.01)
	assert_almost_eq(forearm.rotation.x, bent, 0.1)
	sprite._animator._process(1.0)
	assert_almost_eq(forearm.rotation.x, -1.4, 0.05, "back to the held pose")


func test_defending_keeps_the_weapon_up() -> void:
	var sprite: Node3D = _make_fighter(["staff_common"])
	var forearm: Node3D = sprite.find_child("RightForearm", true, false)
	sprite.play_defend_animation()
	assert_lt(forearm.rotation.x, -1.0, "during the guard")
	await sprite.animation_finished
	await get_tree().process_frame
	sprite._animator._process(0.01)
	assert_lt(forearm.rotation.x, -1.0, "after it")


## The names of the parts worn on a limb, without the hand marker and the weapons.
func _worn_on(limb: String, piece: String) -> Array:
	return _model.find_child(limb, true, false).get_children().map(
		func(n: Node) -> String: return n.name).filter(
		func(n: String) -> bool: return n.begins_with(piece + "_"))


func test_plant_arm_helps_the_others_hold_a_big_weapon_in_one_hand() -> void:
	HeroGear.show_items(_model, _pack(["plant_arm_common", "claymore_common", "shield_common"]))
	assert_null(_plant_grip(), "no arm on the back")
	assert_not_null(_held_by("RightHandAttach"))
	assert_not_null(_held_by("LeftHandAttach"), "the shield next to the claymore")
	assert_eq(_worn_on("RightForearm", "vines").size(), 1)
	assert_eq(_worn_on("LeftForearm", "vines").size(), 0)
	HeroGear.show_items(_model, _pack(["plant_arm_common", "shortbow_common", "dagger_common"]))
	assert_eq(_worn_on("LeftForearm", "vines").size(), 1, "around the arm that holds the bow")
	assert_eq(_worn_on("RightForearm", "vines").size(), 0)


func test_plant_arm_shows_before_there_is_a_big_weapon() -> void:
	HeroGear.show_items(_model, _pack(["plant_arm_common"]))
	assert_eq(_worn_on("RightArm", "vines").size(), 1)
	HeroGear.show_items(_model, _pack(["plant_arm_common", "plant_arm_common", "claymore_common"]))
	assert_eq(_worn_on("RightArm", "vines").size(), 1)
	assert_eq(_worn_on("LeftArm", "vines").size(), 1)
	HeroGear.show_items(_model, _pack([]))
	assert_eq(_worn_on("RightArm", "vines").size(), 0)


func test_every_armour_has_a_model_on_every_hero() -> void:
	var looks: Dictionary = {}
	for item: ItemData in ItemDatabase.get_all_items():
		if item.item_type == Enums.ItemType.PASSIVE_GEAR and item.armor_slot in HeroGear._ARMOR_PIECES:
			var material: String = HeroGear.get_armor_material(item)
			assert_ne(material, "", item.id)
			looks[[material, item.armor_slot]] = item.id
	assert_eq(looks.size(), 20, "five pieces in four materials")
	for id in HEROES:
		_model = autofree(CSGCharacterFactory.create_from_character(GameManager.party.roster[id]))
		for look in looks:
			HeroGear.show_items(_model, _pack([looks[look]]))
			var parts: Array = _model.get_meta("hero_gear")
			assert_gt(parts.size(), 0, "%s on %s" % [looks[look], id])
			for part: Node3D in parts:
				assert_true(String(part.name).begins_with(HeroGear._ARMOR_PIECES[look[1]]), part.name)


func test_armour_goes_on_the_limbs_it_covers() -> void:
	HeroGear.show_items(_model, _pack(["plate_helmet_uncommon", "cloth_legs_common"]))
	assert_eq(_worn_on("Head", "helmet").size(), 1)
	assert_eq(_worn_on("LeftThigh", "legs").size(), 1)
	assert_eq(_worn_on("Chest", "chest").size(), 0)
	HeroGear.show_items(_model, _pack(["cloth_legs_common"]))
	assert_eq(_worn_on("Head", "helmet").size(), 0, "taken off")
	assert_eq(_worn_on("LeftThigh", "legs").size(), 1)


func test_leg_armour_takes_the_place_of_the_skirt() -> void:
	_model = autofree(CSGCharacterFactory.create_from_character(GameManager.party.roster["mage"]))
	var skirt: Node3D = _model.find_child("loose_skirt", true, false)
	HeroGear.show_items(_model, _pack(["cloth_legs_common"]))
	assert_false(skirt.visible)
	HeroGear.show_items(_model, _pack(["plate_helmet_uncommon"]))
	assert_true(skirt.visible, "back with the other pieces of armour")


func test_only_vex_commands_plants_for_now() -> void:
	for id in HEROES:
		assert_eq(GameManager.party.grid_inventories[id].commands_plants, id == "rogue", id)


## Vex has four weapons with two Plant Arms, three with one; a big one counts for two.
func test_what_who_commands_plants_can_hold() -> void:
	var sword := "sword_common"
	var big := "claymore_common"
	var arm := "plant_arm_common"
	for load_out: Array in [[[arm, sword, sword, sword], 3], [[arm, big, sword], 2],
			[[arm, arm, sword, sword, sword, sword], 4], [[arm, arm, big, sword, sword], 3],
			[[arm, arm, big, big], 2]]:
		var pack: GridInventory = _pack(load_out[0], true)
		assert_true(pack.get_used_hand_slots() <= pack.get_available_hand_slots(), str(load_out[0]))
		HeroGear.show_items(_model, pack)
		assert_eq(_model.find_children("HeldWeapon", "", true, false).size(), load_out[1], str(load_out[0]))
		for marker: Node in _model.find_children("*Attach", "Marker3D", true, false) \
				+ _model.find_children("Grip", "Marker3D", true, false):
			assert_lt(marker.find_children("HeldWeapon*", "", false, false).size(), 2, "one weapon per fist")


## Kael holds two big weapons with two Plant Arms, one and a small one with one.
func test_what_the_others_can_hold() -> void:
	for load_out: Array in [[["plant_arm_common", "sword_common", "mace_common"], 0],
			[["plant_arm_common", "claymore_common", "sword_common"], 1],
			[["plant_arm_common", "plant_arm_common", "claymore_common", "war_hammer_common"], 2]]:
		var pack: GridInventory = _pack(load_out[0])
		assert_eq(pack.get_used_hand_slots(), 2, str(load_out[0]))
		HeroGear.show_items(_model, pack)
		assert_not_null(_held_by("RightHandAttach"))
		assert_not_null(_held_by("LeftHandAttach"))
		assert_null(_model.find_child("TwoHandGrip", true, false), "each hand has its own weapon")


func test_the_plant_hand_stays_away_from_the_hero_s_own() -> void:
	HeroGear.show_items(_model, _pack(
		["plant_arm_common", "plant_arm_common", "sword_common", "sword_common", "sword_common", "sword_common"], true))
	for grip: Node3D in _model.find_children("Grip", "Marker3D", true, false):
		for hand in ["RightHandAttach", "LeftHandAttach"]:
			var own: Node3D = _model.find_child(hand, true, false)
			assert_gt(grip.global_position.distance_to(own.global_position), 0.6, hand)


## From the fist to the handle, between the two places to hold it; the fist may slide.
func _get_gap_to_handle(weapon: Node3D, fist: Node3D) -> float:
	var root: Node3D = weapon.get_child(0)
	var ends: Array = ["grip", "off_grip"].map(func(socket: String) -> Vector3:
		return root.global_transform * HeroGear._find_socket(weapon, socket, Vector3.INF))
	return Geometry3D.get_closest_point_to_segment(fist.global_position, ends[0], ends[1]) \
		.distance_to(fist.global_position)


func _get_gap(weapon: Node3D, fist: Node3D) -> float:
	var off_grip: Vector3 = HeroGear._find_socket(weapon, "off_grip", Vector3.INF)
	return fist.global_position.distance_to((weapon.get_child(0) as Node3D).global_transform * off_grip)


func test_every_two_handed_weapon_has_a_place_for_the_second_hand() -> void:
	var count: int = 0
	for item: ItemData in ItemDatabase.get_all_items():
		if item.item_type != Enums.ItemType.ACTIVE_TOOL or item.hand_slots_required < 2:
			continue
		var weapon: Node3D = autofree(HeroGear.make_weapon(HeroGear.get_model_name(item)))
		assert_true(HeroGear._find_socket(weapon, "off_grip", Vector3.INF).is_finite(), item.id)
		count += 1
	assert_gt(count, 50)


func test_both_hands_hold_a_two_handed_weapon() -> void:
	for id in HEROES:
		for item in ["claymore", "war_hammer", "axe", "great_axe", "halberd", "staff", "shortbow", "longbow", "crossbow"]:
			var hero: Node3D = CSGCharacterFactory.create_from_character(GameManager.party.roster[id])
			add_child_autofree(hero)
			HeroGear.show_items(hero, _pack([item + "_common"]))
			HeroGear.bend_elbows(hero)
			var grip: TwoHandGrip = hero.find_child("TwoHandGrip", true, false)
			assert_not_null(grip, item)
			grip.hold()
			var weapon: Node3D = hero.find_child("HeldWeapon", true, false)
			var on_right: bool = weapon.get_parent().name == "RightHandAttach"
			var other: Node3D = hero.find_child("LeftHandAttach" if on_right else "RightHandAttach", true, false)
			assert_lt(_get_gap_to_handle(weapon, other), 0.03, "%s, %s" % [id, item])
			var chest: MeshInstance3D = hero.find_child("Chest", true, false)
			var body: AABB = chest.get_aabb()
			for hand in ["LeftHandAttach", "RightHandAttach"]:
				var at: Vector3 = chest.to_local((hero.find_child(hand, true, false) as Node3D).global_position)
				assert_true(at.z > body.end.z or absf(at.x) > body.end.x or at.y > body.end.y,
					"%s, %s: %s in the body, %s" % [id, item, hand, at])


func test_both_hands_stay_on_the_weapon_in_a_blow_and_the_clip_gets_its_pose_back() -> void:
	HeroGear.show_items(_model, _pack(["claymore_common"]))
	var clips := PoseAnimPlayer.new()
	add_child_autofree(clips)
	clips.bind(_model)
	var grip: TwoHandGrip = _model.find_child("TwoHandGrip", true, false)
	var weapon: Node3D = _held_by("RightHandAttach")
	var arm: Node3D = _model.find_child("LeftArm", true, false)
	for clip in ["attack_slash", "run", "stance_melee", "stance_guard"]:
		clips.set_clip_data(PoseAnimPlayer.load_clip(clip))
		for step in range(8):
			grip.release()
			clips.apply_at(clips.get_length() * step / 8.0)
			var animated: Basis = arm.basis
			grip.hold()
			assert_lt(_get_gap_to_handle(weapon, _model.find_child("LeftHandAttach", true, false)), 0.03,
				"%s, step %d" % [clip, step])
			grip.release()
			assert_true(arm.basis.is_equal_approx(animated), "%s keeps its pose" % clip)


func test_arms_are_free_again_without_the_weapon() -> void:
	var arm: Node3D = _model.find_child("LeftArm", true, false)
	var rest: Basis = arm.basis
	HeroGear.show_items(_model, _pack(["claymore_common"]))
	(_model.find_child("TwoHandGrip", true, false) as TwoHandGrip).hold()
	assert_false(arm.basis.is_equal_approx(rest))
	HeroGear.show_items(_model, _pack([]))
	assert_true(arm.basis.is_equal_approx(rest))
	assert_null(_model.find_child("TwoHandGrip", true, false))


func test_both_plant_hands_hold_the_second_big_weapon() -> void:
	HeroGear.show_items(_model, _pack(
		["plant_arm_common", "plant_arm_common", "claymore_common", "war_hammer_common"], true))
	var grips: Array[Node] = _model.find_children("Grip", "Marker3D", true, false)
	var weapon: Node3D = grips[0].get_node("HeldWeapon")
	assert_lt(_get_gap(weapon, grips[1]), 0.03)


## What the player does falls between two pictures: it must not find the arms bent.
func test_after_a_picture_the_arms_have_their_animated_pose() -> void:
	HeroGear.show_items(_model, _pack(["claymore_common"]))
	var grip: TwoHandGrip = _model.find_child("TwoHandGrip", true, false)
	var arm: Node3D = _model.find_child("RightArm", true, false)
	arm.rotation_degrees = Vector3(-150, 0, -24)
	grip._before_picture()
	assert_almost_eq(arm.rotation_degrees, Vector3(-150, 0, -24), Vector3.ONE * 0.01, "the same angles, for the tweens")


func test_stances_between_pictures_leave_the_rest_pose_alone() -> void:
	var sprite: Node3D = _make_fighter(["claymore_common"])
	var grip: TwoHandGrip = sprite.find_child("TwoHandGrip", true, false)
	var arms: Array = ["LeftArm", "LeftHand", "RightArm", "RightHand"].map(
		func(part: String) -> Node3D: return sprite.find_child(part, true, false))
	var rests: Array = arms.map(func(part: Node3D) -> Basis: return part.basis)
	for i in range(3):
		grip._before_picture()
		sprite.set_stance(sprite.Stance.MELEE)
		sprite._pose_player._process(0.3)
		grip._before_picture()
		sprite.set_stance(sprite.Stance.NEUTRAL)
	for i in range(arms.size()):
		assert_true((arms[i] as Node3D).basis.is_equal_approx(rests[i]), arms[i].name)


func test_the_weapon_keeps_its_size_after_minutes_of_pictures() -> void:
	HeroGear.show_items(_model, _pack(["claymore_common"]))
	HeroGear.bend_elbows(_model)
	var grip: TwoHandGrip = _model.find_child("TwoHandGrip", true, false)
	for i in range(2000):
		grip._before_picture()
	for part: Node3D in grip._lead + grip._off:
		assert_almost_eq(part.scale, Vector3.ONE, Vector3.ONE * 0.001, part.name)
