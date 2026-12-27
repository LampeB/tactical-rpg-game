extends GutTest
## A party that falls in a dungeon is back in the village as it was before it left
## (docs/decisions/2026-12-26-defeat-undoes-the-dungeon.md). Real village, real dungeon,
## real fight; only the last blow is forced.

const HubScene = preload("res://scenes/hub/hub.tscn")
const _MissionLauncher = preload("res://scripts/utils/mission_launcher.gd")

const RUN_ID := "run_defeat"

var _hub: Node
var _mission: MissionData
var _hero: String


func before_each() -> void:
	_reset_tutorials()
	GameManager.new_game()
	SceneManager.clear_stack()
	_mission = preload("res://data/missions/mission_easy_01.tres")
	_hero = GameManager.party.squad[0]
	GameManager.mark_mission_complete("done_before")
	GameManager.party.unlocked_passives[_hero] = ["passive_before"]
	_hub = HubScene.instantiate()
	get_tree().root.add_child(_hub)
	get_tree().current_scene = _hub
	await get_tree().process_frame


func after_each() -> void:
	await _settle()
	var current: Node = get_tree().current_scene
	if is_instance_valid(current):
		current.queue_free()
	SceneManager.clear_stack()
	get_tree().current_scene = null
	DungeonManager.take_pending_run()
	DungeonManager.set_run_owner(null)
	_reset_tutorials()


func _reset_tutorials() -> void:
	TutorialManager._is_showing = false
	TutorialManager._current_id = ""
	TutorialManager._queue.clear()
	if TutorialManager._canvas:
		TutorialManager._canvas.visible = false
	get_tree().paused = false


func _dismiss_tutorial() -> void:
	if TutorialManager.is_showing():
		TutorialManager._dismiss()


func _settle() -> void:
	while SceneManager.is_transitioning():
		_dismiss_tutorial()
		await get_tree().process_frame


func _open_dungeon(data: Dictionary) -> Node3D:
	SceneManager.push_scene(_MissionLauncher.DUNGEON_WORLD_SCENE, data)
	await _settle()
	return get_tree().current_scene


func _start_mission() -> Node3D:
	DungeonManager.register_generated_dungeon(_MissionLauncher.build_dungeon(_mission, RUN_ID, 21))
	return await _open_dungeon(_MissionLauncher.build_dungeon_scene_data(_mission, RUN_ID))


func _count_everywhere(item_id: String) -> int:
	var items: Array = GameManager.party.list_carried() + GameManager.party.stash
	return items.filter(func(item: ItemData) -> bool: return item.id == item_id).size()


## What a dungeon changes: gold, an item found and one used, wounds, a sold attribute, a learned
## recipe, flags, a quest item, a mission done.
func _live_through_the_dungeon() -> void:
	var party: Party = GameManager.party
	GameManager.add_gold(500)
	party.stash.append(ItemDatabase.get_item("sword_common"))
	var bag: GridInventory = party.grid_inventories[_hero]
	if not bag.placed_items.is_empty():
		bag.remove_item(bag.placed_items[0])
	party.set_current_hp(_hero, 1)
	party.roster[_hero].luck -= 1
	party.quest_items["found_there"] = 2
	GameManager.mark_mission_complete("done_there")
	party.unlocked_passives[_hero].append("passive_there")
	party.known_recipes[_hero] = ["a_recipe_found_there"]
	GameManager.set_flag("found_in_the_dungeon")
	GameManager.set_flag(TutorialManager.FLAG_PREFIX + "read_there")


## The game without what a defeat leaves alone.
func _describe_game() -> Dictionary:
	var game: Dictionary = SaveManager.snapshot_game()
	for key in ["save_timestamp", "playtime_seconds", "player_step_count", "overworld_position"]:
		game.erase(key)
	var flags: Dictionary = game["story_flags"]
	for flag in flags.keys():
		if str(flag).begins_with(TutorialManager.FLAG_PREFIX) \
				or flag in ["overworld_position", "player_step_count"]:
			flags.erase(flag)
	# as a save would hold it: numbers of one kind
	return JSON.parse_string(JSON.stringify(game))


func _lose_boss_fight(dw: Node3D) -> void:
	for rd in dw._dungeon_data.rooms:
		if rd.room_type == Enums.RoomType.BOSS:
			dw._player.position = dw._room_world_pos(rd.id)
	dw._check_room_entry()
	var deadline: int = Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < deadline and not (dw._combat_bridge
			and dw._combat_bridge._orchestrator and dw._combat_bridge._orchestrator._combat_manager):
		_dismiss_tutorial()
		await get_tree().process_frame
	var fight: CombatManager = dw._combat_bridge._orchestrator._combat_manager
	for hero in fight.player_entities:
		hero.current_hp = 0
		hero.is_dead = true
	fight._check_combat_end()
	deadline = Time.get_ticks_msec() + 10000
	while get_tree().current_scene != _hub and Time.get_ticks_msec() < deadline:
		_dismiss_tutorial()
		await get_tree().process_frame
	await _settle()


func test_a_lost_fight_undoes_the_mission() -> void:
	var before: Dictionary = _describe_game()
	var swords: int = _count_everywhere("sword_common")
	var dw: Node3D = await _start_mission()
	_live_through_the_dungeon()
	assert_ne(_describe_game(), before, "the dungeon changed the game")
	SaveManager._playtime_accumulator = 1234.0

	await _lose_boss_fight(dw)

	assert_same(get_tree().current_scene, _hub, "back in the village")
	assert_eq(_describe_game(), before, "everything is as it was before leaving")
	assert_eq(_count_everywhere("sword_common"), swords)
	assert_gt(GameManager.party.get_current_hp(_hero), 1)
	assert_false(GameManager.is_mission_complete(_mission.id))
	assert_true(GameManager.has_flag(TutorialManager.FLAG_PREFIX + "read_there"), "tutorials stay read")
	assert_gte(SaveManager._playtime_accumulator, 1234.0, "the time played goes on")
	assert_true(_hub._player.is_physics_processing(), "the party walks in the village")
	assert_eq(AudioManager._current_ambient_key, "town")


func test_a_lost_fight_brings_back_to_the_town_of_departure() -> void:
	_hub.free()
	_hub = load("res://scenes/hub/tarvil.tscn").instantiate()
	get_tree().root.add_child(_hub)
	get_tree().current_scene = _hub
	await get_tree().process_frame
	var dw: Node3D = await _start_mission()
	await _lose_boss_fight(dw)
	assert_same(get_tree().current_scene, _hub)
	assert_eq(Towns.get_current().id, "tarvil")


func test_a_dungeon_reopened_from_a_save_still_knows_the_game_before() -> void:
	var before: Dictionary = _describe_game()
	var dw: Node3D = await _start_mission()
	_live_through_the_dungeon()
	# Through JSON, as a save does, then the dungeon opens again from the village.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(SaveManager._serialize()))
	SceneManager.pop_scene()
	await _settle()
	SaveManager._deserialize(saved)
	dw = await _open_dungeon({"resume_run": DungeonManager.take_pending_run()})
	assert_ne(_describe_game(), before, "the save holds what the dungeon changed")

	await _lose_boss_fight(dw)

	assert_same(get_tree().current_scene, _hub)
	assert_eq(_describe_game(), before)


func test_a_fight_won_with_nobody_standing_is_lost() -> void:
	var before: Dictionary = _describe_game()
	var dw: Node3D = await _start_mission()
	_live_through_the_dungeon()
	for id in GameManager.party.squad:
		GameManager.party.set_current_hp(id, 0)
	dw._on_combat_ended({"victory": true}, "boss")
	assert_eq(DungeonManager.snapshot_active_run(), {}, "a save during the fade is one of the village")
	await _settle()
	assert_same(get_tree().current_scene, _hub)
	assert_eq(_describe_game(), before)


func test_fleeing_keeps_the_party_in_the_dungeon() -> void:
	var dw: Node3D = await _start_mission()
	_live_through_the_dungeon()
	var gold: int = GameManager.gold
	dw._on_combat_ended({"victory": false, "player_fled": true}, "boss")
	await _settle()
	assert_same(get_tree().current_scene, dw)
	assert_eq(GameManager.gold, gold)
	assert_eq(GameManager.party.get_current_hp(_hero), 1)


func test_the_camp_of_the_village_shows_the_gear_from_before() -> void:
	_hub._game_menu.toggle()
	await get_tree().process_frame
	var hero: Node3D = _hub._game_menu._stage._heroes["warrior"]
	_hub._game_menu.toggle()
	await get_tree().create_timer(0.6).timeout
	assert_true(hero._model.has_meta(HeroGear.HOLD_RIGHT), "the warrior starts with a sword")
	var dw: Node3D = await _start_mission()
	var bag: GridInventory = GameManager.party.grid_inventories["warrior"]
	for placed in bag.placed_items.duplicate():
		bag.remove_item(placed)
	EventBus.inventory_changed.emit("warrior")
	assert_false(hero._model.has_meta(HeroGear.HOLD_RIGHT), "disarmed in the dungeon")

	dw._on_combat_ended({"victory": false}, "boss")
	await _settle()

	assert_true(hero._model.has_meta(HeroGear.HOLD_RIGHT))
