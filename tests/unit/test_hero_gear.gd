extends GutTest
## HeroGear: the items of a backpack shown on the hero's model, the Skeletal Arm
## and the weapon in its hand (docs/characters-and-party.md).

const HEROES: Array[String] = ["warrior", "mage", "rogue"]

var _model: Node3D


func before_each() -> void:
	GameManager.new_game()
	_model = CSGCharacterFactory.create_from_character(GameManager.party.roster["warrior"])
	add_child_autofree(_model)


## A backpack holding the items in this order, wherever they fit on a real grid.
func _pack(ids: Array) -> GridInventory:
	var inventory := GridInventory.new(GameManager.party.roster["warrior"].grid_template)
	for id in ids:
		var placed := GridInventory.PlacedItem.new()
		placed.item_data = ItemDatabase.get_item(id)
		assert_not_null(placed.item_data, "%s should exist" % id)
		inventory.placed_items.append(placed)
	return inventory


func _held_by(marker: String) -> Node:
	var hand: Node = _model.find_child(marker, true, false)
	return hand.get_node_or_null("HeldWeapon") if hand else null


func _bone_grip() -> Node:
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
	assert_null(_bone_grip())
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


func test_skeletal_arm_shows_and_holds_the_third_weapon() -> void:
	HeroGear.show_items(_model, _pack(["skeleton_arm_common", "sword_common", "mace_common"]))
	assert_not_null(_bone_grip(), "the arm shows as soon as it is in the backpack")
	assert_null(_bone_grip().get_node_or_null("HeldWeapon"), "two weapons: the bone hand is free")
	HeroGear.show_items(_model, _pack(["skeleton_arm_common", "sword_common", "mace_common", "dagger_common"]))
	assert_not_null(_bone_grip().get_node_or_null("HeldWeapon"))


func test_two_handed_weapon_leaves_the_next_one_to_the_bone_hand() -> void:
	var claymore: ItemData = ItemDatabase.get_item("claymore_common")
	assert_eq(claymore.hand_slots_required, 2)
	HeroGear.show_items(_model, _pack(["dagger_common", "claymore_common", "skeleton_arm_common"]))
	assert_not_null(_held_by("RightHandAttach"))
	assert_null(_held_by("LeftHandAttach"), "the claymore takes both hands")
	assert_not_null(_bone_grip().get_node_or_null("HeldWeapon"))


func test_every_skeletal_arm_item_shows_the_arm() -> void:
	var count: int = 0
	for item: ItemData in ItemDatabase.get_all_items():
		if item.bonus_hand_slots > 0:
			HeroGear.show_items(_model, _pack([item.id]))
			assert_not_null(_bone_grip(), item.id)
			count += 1
	assert_eq(count, 6)


func test_items_taken_out_leave_the_model() -> void:
	HeroGear.show_items(_model, _pack(["skeleton_arm_common", "sword_common"]))
	HeroGear.show_items(_model, _pack([]))
	assert_null(_held_by("RightHandAttach"))
	assert_null(_bone_grip())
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
	assert_gt(player.find_children("HeldWeapon", "", true, false).size(), 0, "kept when the party is rebuilt")
