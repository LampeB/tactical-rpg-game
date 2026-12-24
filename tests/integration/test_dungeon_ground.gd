extends GutTest
## What the party leaves in the rooms of a dungeon, where the stash is closed
## (docs/loot-and-economy.md, "In a dungeon").

const DungeonWorldScene = preload("res://scenes/dungeon_world/dungeon_world.tscn")
const _MissionLauncher = preload("res://scripts/utils/mission_launcher.gd")

var _dw: Node3D
var _mission: MissionData


func before_each() -> void:
	GameManager.new_game()
	_mission = MissionDatabase.get_mission("mission_easy_01")
	DungeonManager.register_generated_dungeon(_MissionLauncher.build_dungeon(_mission, "ground_run", 21))
	_dw = await _open_dungeon(_MissionLauncher.build_dungeon_scene_data(_mission, "ground_run"))


func after_each() -> void:
	DungeonManager.take_pending_run()
	DungeonManager.set_run_owner(null)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _open_dungeon(data: Dictionary) -> Node3D:
	var dw: Node3D = DungeonWorldScene.instantiate()
	add_child_autofree(dw)
	await get_tree().process_frame
	dw.receive_data(data)
	return dw


func _put_down(id: String) -> ItemData:
	var item: ItemData = ItemDatabase.get_item(id)
	GameManager.party.add_to_store(item)
	EventBus.stash_changed.emit()
	return item


func _other_room() -> String:
	for rd in _dw._dungeon_data.rooms:
		if rd.id != _dw._current_room_id:
			return rd.id
	return ""


func test_the_stash_is_closed_in_the_dungeon() -> void:
	var stash: Array = GameManager.party.stash.duplicate()
	assert_true(GameManager.party.is_stash_closed)
	var sword: ItemData = _put_down("sword_common")
	assert_eq(GameManager.party.stash, stash)
	assert_eq(GameManager.party.get_store(), [sword])


func test_each_room_keeps_what_was_left_in_it() -> void:
	var first: String = _dw._current_room_id
	var sword: ItemData = _put_down("sword_common")
	_dw._current_room_id = _other_room()
	assert_true(GameManager.party.get_store().is_empty())
	assert_false(_dw._ground.is_in_reach(_dw._player.position), "the sack is of another room")
	_dw._current_room_id = first
	assert_eq(GameManager.party.get_store(), [sword])


func test_a_sack_stands_by_the_party_while_something_lies_there() -> void:
	assert_true(_dw._ground._sacks.is_empty())
	var sword: ItemData = _put_down("sword_common")
	assert_not_null(_dw._ground._sacks[_dw._current_room_id].mesh)
	assert_true(_dw._ground.is_in_reach(_dw._player.position))
	GameManager.party.remove_from_store(sword)
	EventBus.stash_changed.emit()
	assert_true(_dw._ground._sacks.is_empty())


func test_the_sack_stands_away_from_the_prop_and_the_walls() -> void:
	var centre: Vector3 = _dw._room_world_pos(_dw._current_room_id)
	for distance in [0.0, 2.0, 7.0]:
		_dw._ground.clear()
		_dw._current_room_id = _dw._current_room_id
		GameManager.party.add_to_store(ItemDatabase.get_item("sword_common"))
		var at: Vector3 = centre + Vector3(distance, 0.0, 0.0)
		_dw._ground.refresh(at, centre)
		var sack: Vector3 = _dw._ground._sacks[_dw._current_room_id].position
		var from_centre: float = Vector2(sack.x - centre.x, sack.z - centre.z).length()
		assert_true(_dw._ground.is_in_reach(at))
		assert_gt(from_centre, 1.0)
		assert_lt(from_centre, 7.0)


func test_the_prompt_speaks_of_the_sack() -> void:
	_put_down("sword_common")
	_dw._check_interact_prompt()
	assert_true(_dw._sack_in_reach)
	_dw._player.position += Vector3(50.0, 0.0, 0.0)
	_dw._check_interact_prompt()
	assert_false(_dw._sack_in_reach)


func test_the_sacks_are_hidden_during_a_fight() -> void:
	_put_down("sword_common")
	_dw._begin_combat_view(_dw._current_room_id)
	assert_false(_dw._ground.visible)
	_dw._end_combat_view()
	assert_true(_dw._ground.visible)


func test_what_was_left_is_saved_with_its_rarity_and_place() -> void:
	var room: String = _dw._current_room_id
	GameManager.party.add_to_store(ItemUpgradeSystem.create_upgraded_item(ItemDatabase.get_item("sword_common")))
	EventBus.stash_changed.emit()
	var at: Vector3 = _dw._ground._sacks[room].position
	var stash: Array = SaveManager.pack_items(GameManager.party.stash)
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveManager._serialize()))
	SaveManager._deserialize(data)
	assert_eq(SaveManager.pack_items(GameManager.party.stash), stash, "the real stash is saved as it is")
	assert_false(GameManager.party.is_stash_closed, "open until the run is resumed")
	var dw: Node3D = await _open_dungeon({"resume_run": DungeonManager.take_pending_run()})
	var store: Array = GameManager.party.get_store()
	assert_eq(store.size(), 1)
	assert_eq(store[0].rarity, Enums.Rarity.UNCOMMON)
	assert_almost_eq(dw._ground._sacks[room].position.x, at.x, 0.01)
	assert_almost_eq(dw._ground._sacks[room].position.z, at.z, 0.01)


func test_a_run_saved_before_the_rule_has_nothing_left() -> void:
	var run: Dictionary = _dw.snapshot_run()
	run.erase("left_items")
	_dw.apply_run_state(run)
	assert_eq(_dw._ground.count_left(), 0)


func test_leaving_opens_the_stash_and_loses_what_was_left() -> void:
	var stash: Array = GameManager.party.stash.duplicate()
	_put_down("sword_common")
	_dw._do_exit_leave()
	assert_false(GameManager.party.is_stash_closed)
	assert_eq(GameManager.party.get_store(), stash)


func test_the_end_of_the_scene_opens_the_stash() -> void:
	_dw.free()
	assert_false(GameManager.party.is_stash_closed)


func test_the_end_of_an_older_scene_leaves_the_new_one_alone() -> void:
	var dw: Node3D = await _open_dungeon(_MissionLauncher.build_dungeon_scene_data(_mission, "ground_run"))
	_dw.free()
	assert_true(GameManager.party.is_stash_closed)
	assert_not_null(dw)


func test_a_gift_goes_to_a_backpack_else_on_the_ground() -> void:
	var party: Party = GameManager.party
	var hero: String = party.squad[1]
	var potion: ItemData = ItemDatabase.get_item("potion_common")
	for id in party.squad:
		var bag: GridInventory = party.grid_inventories[id]
		for placed in bag.get_all_placed_items().duplicate():
			bag.remove_item(placed)
	assert_eq(party.receive(potion, hero), "in %s's backpack" % party.roster[hero].display_name)
	assert_eq(party.grid_inventories[hero].get_all_placed_items().size(), 1)
	while party.receive(potion) != "on the ground":
		pass
	assert_eq(party.get_store(), [potion])


func test_the_way_out_tells_what_will_be_lost() -> void:
	_put_down("sword_common")
	for rd in _dw._dungeon_data.rooms:
		_dw._cleared_rooms[rd.id] = true
	_dw._open_exit_panel()
	var texts: Array = _dw._room_panel.find_children("*", "Label", true, false).map(
		func(label: Label) -> String: return label.text)
	assert_true(texts.any(func(text: String) -> bool: return text.contains("1 item left in the rooms")), str(texts))
