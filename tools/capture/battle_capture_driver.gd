extends Node
## Plays a battle automatically for video capture. See battle_capture.gd for usage.
## Each player turn: pause on the turn, open the action category, pick an option,
## hover the target, confirm. Alternates basic attacks and skills so both camera
## paths are visible. Quits a few seconds after victory/defeat or after max_seconds.

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"
const DUNGEON_SCENE := "res://scenes/dungeon_world/dungeon_world.tscn"
const DUNGEON_SETTLE_SECONDS := 1.5
const FOREST_SCENE := "res://scenes/maps/forest_clearing.tscn"
const DEFAULT_MISSION := "mission_medium_01"
const DEFAULT_SEED := 1234
const DEFAULT_MAX_SECONDS := 120.0
const END_HOLD_SECONDS := 3.0

## Pacing (seconds), tuned so a reviewer can follow each step.
const TURN_START_PAUSE := 1.2
const MENU_STEP_PAUSE := 1.0
const TARGET_HOVER_PAUSE := 1.2
const HOVER_PAUSE := 0.8

## Mirrors CombatOrchestrator.BattleState (INIT, PLAYER_ACTION, TARGET_SELECT, ENEMY_ACTION, ANIMATING, VICTORY, DEFEAT)
const STATE_PLAYER_ACTION := 1
const STATE_VICTORY := 5
const STATE_DEFEAT := 6

var _mission_id: String = DEFAULT_MISSION
var _dungeon_id: String = ""  ## --dungeon=<id>: fight in the first combat room of that dungeon
var _max_seconds: float = DEFAULT_MAX_SECONDS
var _with_background: bool = true
var _elapsed: float = 0.0
var _busy: bool = false
var _ending: bool = false
var _player_turns: int = 0
var _caption: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var rng_seed: int = DEFAULT_SEED
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i in range(args.size()):
		var a: String = args[i]
		if a.begins_with("--mission="):
			_mission_id = a.substr(10)
		elif a.begins_with("--seed="):
			rng_seed = int(a.substr(7))
		elif a.begins_with("--max-seconds="):
			_max_seconds = float(a.substr(14))
		elif a == "--no-background":
			_with_background = false
		elif a.begins_with("--dungeon="):
			_dungeon_id = a.substr(10)
	seed(rng_seed)
	_build_caption()
	if args.has("--attach") or args.has("--autoplay"):
		# Another scene already started the battle (e.g. the VoxelGen test scene)
		_mark_tutorials_seen()
		return
	if _dungeon_id.is_empty():
		_start_battle()
	else:
		_start_dungeon_combat()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed > _max_seconds and not _ending:
		_finish("time limit reached")
		return
	if get_tree().paused and TutorialManager.get("_is_showing"):
		TutorialManager._dismiss()
	var battle: Node = _get_combat()
	if battle == null or _busy or _ending:
		return
	var state: int = battle.get("_state")
	if state == STATE_VICTORY or state == STATE_DEFEAT:
		_finish("victory" if state == STATE_VICTORY else "defeat")
	elif state == STATE_PLAYER_ACTION:
		_play_player_turn(battle)


func _start_battle() -> void:
	GameManager.new_game()
	_mark_tutorials_seen()
	var mission: MissionData = load("res://data/missions/%s.tres" % _mission_id) as MissionData
	if mission == null:
		push_error("[Capture] Mission not found: %s" % _mission_id)
		get_tree().quit(1)
		return
	var encounter: EncounterData = MissionLauncher.resolve_encounter(mission)
	if _with_background:
		_preload_background()
	var data: Dictionary = MissionLauncher.build_battle_data(mission, encounter, GameManager.party.grid_inventories)
	SceneManager.push_scene(BATTLE_SCENE, data)


func _start_dungeon_combat() -> void:
	## Open the dungeon, put the party at the west door of its first combat room
	## and start that room's fight (what walking into it does).
	GameManager.new_game()
	_mark_tutorials_seen()
	SceneManager.push_scene(DUNGEON_SCENE, {"dungeon_id": _dungeon_id})
	await _wait(DUNGEON_SETTLE_SECONDS)
	var world: Node = get_tree().current_scene
	if world == null or world.scene_file_path != DUNGEON_SCENE:
		push_error("[Capture] Dungeon scene did not open")
		get_tree().quit(1)
		return
	var data: DungeonData = world.get("_dungeon_data")
	if data == null:
		push_error("[Capture] Dungeon not found: %s" % _dungeon_id)
		get_tree().quit(1)
		return
	var room: RoomData = null
	for i in range(data.rooms.size()):
		var rd: RoomData = data.rooms[i]
		if (rd.room_type == Enums.RoomType.COMBAT or rd.room_type == Enums.RoomType.BOSS) \
				and not rd.encounter_id.is_empty():
			room = rd
			break
	if room == null:
		push_error("[Capture] No combat room in dungeon %s" % _dungeon_id)
		get_tree().quit(1)
		return
	var player: Node3D = world.get("_player")
	player.global_position = world.call("_room_world_pos", room.id) + Vector3(-6.0, 0.0, 0.0)
	world.set("_prev_room_id", room.id)
	world.call("_sync_fps_camera")  # camera at the eyes, as when walking in
	world.call("_reveal_room", room.id)
	world.call("_start_dungeon_combat", room)


func _mark_tutorials_seen() -> void:
	## Tutorials pause the tree: mark them all as seen so the capture runs unattended.
	var ids: Array = TutorialManager.TUTORIALS.keys()
	for i in range(ids.size()):
		var tutorial_id: String = ids[i]
		GameManager.set_flag(TutorialManager.FLAG_PREFIX + tutorial_id)


func _preload_background() -> void:
	## Same background setup as mission_briefing.gd
	var bg: Node3D = (load(FOREST_SCENE) as PackedScene).instantiate() as Node3D
	bg.tree_entered.connect(func() -> void:
		if bg.has_method("_generate_all"):
			bg._generate_all(), CONNECT_ONE_SHOT)
	GameManager.preloaded_battle_bg = bg
	GameManager.preloaded_battle_arena_center = MissionLauncher.BATTLE_ARENA_CENTER
	GameManager.preloaded_battle_arena_rotation = 0.0


func _get_combat() -> Node:
	## The combat state machine (CombatOrchestrator) of the running battle scene.
	var scene: Node = get_tree().current_scene
	if scene and scene.scene_file_path == BATTLE_SCENE:
		return scene.get("_orchestrator")
	if scene and scene.scene_file_path == DUNGEON_SCENE:
		var bridge: Node = scene.get("_combat_bridge")
		if bridge and is_instance_valid(bridge):
			return bridge.get("_orchestrator")
	return null


func _play_player_turn(battle: Node) -> void:
	_busy = true
	var cm: CombatManager = battle.get("_combat_manager")
	var entity: CombatEntity = cm.current_entity
	var menu: Node = battle.get("action_menu")
	_player_turns += 1
	_set_caption("%s — tour %d" % [entity.entity_name, _player_turns])
	await _wait(TURN_START_PAUSE)

	var skills: Array = entity.get_available_skills()
	var use_skill: bool = _player_turns % 2 == 0 and not skills.is_empty()
	# Browse the top-level actions like a player would (hover previews the camera)
	var browse: Array[String] = ["_attack_btn", "_skills_btn", "_defend_btn"]
	if use_skill:
		browse = ["_attack_btn", "_defend_btn", "_skills_btn"]
	for btn_name: String in browse:
		var btn: Button = menu.get(btn_name) as Button
		if btn == null or btn.disabled:
			continue
		btn.mouse_entered.emit()
		await _wait(HOVER_PAUSE)
		btn.mouse_exited.emit()
	if use_skill:
		var skill: SkillData = skills[0]
		_set_caption("%s — Compétences" % entity.entity_name)
		menu.call("_on_skills_open")
		await _wait(MENU_STEP_PAUSE)
		await _hover_buttons(menu.get("_skill_buttons"))
		_set_caption("%s — %s" % [entity.entity_name, skill.display_name])
		menu.call("_on_skill_selected", skill)
	else:
		_set_caption("%s — Attaque" % entity.entity_name)
		var weapons: Array = entity.get_equipped_weapons()
		menu.call("_on_attack")
		if weapons.size() > 1:
			await _wait(MENU_STEP_PAUSE)
			await _hover_buttons(menu.get("_weapon_buttons"))
			var weapon: ItemData = weapons[0]
			_set_caption("%s — Attaque (%s)" % [entity.entity_name, weapon.display_name])
			menu.call("_on_weapon_selected", weapon)
	await _wait(MENU_STEP_PAUSE)

	var target: CombatEntity = _pick_target(battle, cm)
	if target == null:
		push_warning("[Capture] No valid target, cancelling action")
		menu.call("go_back")
		_busy = false
		return
	# Hover another target first, then the chosen one
	var other: CombatEntity = _pick_target(battle, cm, target)
	if other != null:
		battle.call("_on_entity_bar_mouse_entered", other)
		await _wait(HOVER_PAUSE)
		battle.call("_on_entity_bar_mouse_exited", other)
	_set_caption("%s → %s" % [entity.entity_name, target.entity_name])
	battle.call("_on_entity_bar_mouse_entered", target)
	await _wait(TARGET_HOVER_PAUSE)
	battle.call("_on_entity_bar_mouse_exited", target)
	battle.call("_on_sprite_clicked", target)
	# Wait until the turn has moved on (animation + enemy turns)
	while is_instance_valid(battle) and battle.get("_state") != STATE_PLAYER_ACTION \
			and battle.get("_state") != STATE_VICTORY and battle.get("_state") != STATE_DEFEAT:
		await get_tree().process_frame
	_set_caption("")
	_busy = false


func _pick_target(battle: Node, cm: CombatManager, exclude: CombatEntity = null) -> CombatEntity:
	var candidates: Array = []
	candidates.append_array(cm.get_alive_enemies())
	candidates.append_array(cm.get_alive_players())
	for i in range(candidates.size()):
		var c: CombatEntity = candidates[i]
		if c == exclude:
			continue
		var hits: Array = battle.call("_get_targets_for_hover", c)
		if not hits.is_empty():
			return c
	return null


func _hover_buttons(buttons: Array) -> void:
	## Hover up to three sub-menu buttons (skills or weapons), like a player browsing.
	for i in range(mini(buttons.size(), 3)):
		var btn: Button = buttons[i] as Button
		if btn == null or not is_instance_valid(btn):
			continue
		btn.mouse_entered.emit()
		await _wait(HOVER_PAUSE)
		btn.mouse_exited.emit()


func _finish(reason: String) -> void:
	_ending = true
	_set_caption("Fin : %s" % reason)
	print("[Capture] Finished (%s) after %.1fs, %d player turns" % [reason, _elapsed, _player_turns])
	await _wait(END_HOLD_SECONDS)
	get_tree().quit()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _build_caption() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 120
	_caption = Label.new()
	_caption.add_theme_font_size_override("font_size", 28)
	_caption.add_theme_color_override("font_outline_color", Color.BLACK)
	_caption.add_theme_constant_override("outline_size", 8)
	_caption.position = Vector2(24, 16)
	layer.add_child(_caption)
	add_child(layer)


func _set_caption(text: String) -> void:
	if _caption:
		_caption.text = text
