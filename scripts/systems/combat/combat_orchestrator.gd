extends Node
## CombatOrchestrator — scene-agnostic turn-based combat state machine.
## Owns CombatManager lifecycle, entity building, UI refresh, animation
## sequencing, VFX, and damage popups. No class_name so it can freely
## access autoloads (GameManager, EventBus, AudioManager, etc.).
##
## Inject all refs before calling start(). Typically done inside the
## host scene's _start_battle() method:
##   battle_world, popup_camera, popup_viewport_offset,
##   arena_center, arena_rotation_y, player_positions, enemy_positions,
##   hud (a CombatHud already in the tree; null in tests).

const BattleSpriteScene: PackedScene    = preload("res://scenes/battle/ui/battle_sprite.tscn")
const DamagePopupScene: PackedScene     = preload("res://scenes/battle/ui/damage_popup.tscn")
const LootGeneratorScript               = preload("res://scripts/systems/loot/loot_generator.gd")
const BattleSpriteScript                = preload("res://scenes/battle/ui/battle_sprite.gd")

const ACTION_DELAY:      float = 0.6
const ENCOUNTER_NAME_TIME: float = 1.4  ## during the walk-in
const LAST_BLOW_TIME:    float = 0.9  ## the last blow and its number, before "Victory!" or "Defeat"
const VICTORY_DELAY:     float = 1.5
const DEFEAT_DELAY:      float = 2.0
const COUNTER_DELAY:     float = 0.4  ## a counter-attack is heard after the blow it answers
const AIM_SLACK:         float = 24.0  ## travel of the mouse (px) before it may aim at someone else
const BATTLE_LOG_PATH         := "res://battle_log.txt"

# ---------- Signals ----------

## Emitted when combat resolves. Keys:
##   victory (bool), player_fled (bool), gold_earned (int),
##   player_entities (Array), enemy_entities (Array),
##   encounter_data (EncounterData).
signal combat_finished(result: Dictionary)

## Emitted at the start of a player turn so the host can move the camera.
signal player_turn_ready(entity: CombatEntity)

## Emitted at the start of an enemy turn so the host can reset the camera.
signal enemy_turn_ready(entity: CombatEntity)

## Emitted when an action produces screen-shake (e.g. crit or AOE skill).
signal camera_shake_requested(intensity: float, duration: float)

## Emitted when the player selects an action category so the host can
## apply a camera preset for that action type.
signal action_category_selected(action_type: int, entity: CombatEntity)

## Emitted when a melee rush cinematic takes over popup_camera, so the host
## stops any camera tween of its own.
signal cinematic_camera_started

## Menu browsing: a top-level action is hovered / left, or the menu is back at its root.
## The host previews the action's camera angle and returns to the resting shot.
signal action_category_hovered(action_type: int, entity: CombatEntity)
signal action_category_unhovered(action_type: int)
signal action_menu_returned(entity: CombatEntity)

## Target selection started, so the host can show who can be aimed at.
signal target_selection_started(entity: CombatEntity, target_type: int)

## Shot of the action sequence while an action resolves (needs camera_config with
## action_sequence_enabled). kind: "windup", "travel", "impact", "impact_area".
## anchor may be null (arena center). mirror: flip a player-side shot to the enemy side.
## cut: switch instantly instead of blending.
signal action_shot_requested(kind: String, anchor: CombatEntity, mirror: bool, cut: bool)

## The attacker is back at its place and the shots of the action are over.
signal _action_played

# ---------- Injected UI (set before start()) ----------

var hud: CombatHud = null

# ---------- Injected 3D / camera refs ----------

var battle_world:          Node3D   = null
## Camera the melee rush moves, and the one that places the damage numbers unless
## view_camera is set.
var popup_camera:          Camera3D = null
## Camera the fight is drawn from when it is not popup_camera (BattleLens).
var view_camera:           Camera3D = null
## Added to popup_camera.unproject_position() to convert SubViewport→screen coords.
## Use Vector2.ZERO when the camera renders to the main viewport (dungeon mode).
var popup_viewport_offset: Vector2  = Vector2.ZERO
## BattleCameraConfig. When set and action_sequence_enabled, actions pause for the
## camera shots (windup lead, enemy windup hold, impact hold). Null = no camera pauses.
var camera_config:         Resource = null

# ---------- Injected arena parameters ----------

var arena_center:    Vector3       = Vector3.ZERO
var arena_rotation_y: float        = 0.0
var player_positions: Array[Vector3] = [
	Vector3(-3.0, 0,  0.0), Vector3(-4.0, 0, 1.0),
	Vector3(-3.5, 0, -1.0), Vector3(-5.0, 0, 0.5),
	]
var enemy_positions: Array[Vector3] = [
	Vector3(3.0, 0,  0.0), Vector3(4.0, 0, 1.0),
	Vector3(3.5, 0, -1.0), Vector3(5.0, 0, 0.5),
	]

## Sprite lookup for host scenes (the dungeon bridge repositions the party at
## the leader's final battle position when combat ends).
func get_entity_sprite(entity: CombatEntity) -> Node3D:
	return _entity_sprites.get(entity)


## The models that can be seen: a dead enemy fades away, a fallen hero stays on the ground.
func get_fighter_models() -> Array[Node3D]:
	var models: Array[Node3D] = []
	var fighters: Array = _entity_sprites.keys()
	for i in range(fighters.size()):
		var entity: CombatEntity = fighters[i]
		if is_instance_valid(_entity_sprites[entity]) and (entity.is_player or not entity.is_dead):
			models.append(_entity_sprites[entity])
	return models


## Where the fighters still in the arena stand, without `entity`.
func get_other_positions(entity: CombatEntity) -> Array[Vector3]:
	var positions: Array[Vector3] = []
	var fighters: Array = _entity_sprites.keys()
	for i in range(fighters.size()):
		var other: CombatEntity = fighters[i]
		var sprite: Node3D = _entity_sprites[other]
		if other != entity and not other.is_dead and is_instance_valid(sprite):
			positions.append(sprite.global_position)
	return positions


## World positions of party members at the moment combat triggered (from DungeonPlayer
## followers). When set, player BattleSprites spawn here instead of the fixed entry
## offset, creating a seamless visual continuation from dungeon exploration.
var party_start_world_positions: Array[Vector3] = []

# ---------- Internal state ----------

enum BattleState { INIT, PLAYER_ACTION, TARGET_SELECT, ENEMY_ACTION, ANIMATING, VICTORY, DEFEAT }
var _state: BattleState = BattleState.INIT

var _encounter_data:    EncounterData = null
var _combat_manager:    CombatManager = null
var _grid_inventories:  Dictionary   = {}
var _dungeon_modifiers: Dictionary   = {}

var _entity_bars:    Dictionary = {}  # CombatEntity → FighterPlate
var _entity_sprites: Dictionary = {}  # CombatEntity → BattleSprite (Node3D)
var _entity_slots:   Dictionary = {}  # CombatEntity → slot index (int)

var _pending_action_type:  int       = -1
var _pending_skill:        SkillData = null
var _pending_target_type:  int       = -1
var _pending_item:         ItemData  = null
var _pending_weapon:       ItemData  = null
var _strike_weapons:       Array     = []    ## Of the blows to come, for the sound of each swing
var _countered: CombatEntity = null  ## Hit by a counter-attack that is not heard yet
var _aimed:                CombatEntity = null  ## under the cursor, or reached with the arrows
## The camera leaves the hero while the target is already being chosen, which makes the
## models slide under the cursor, and they move in place: the aim holds
## until the mouse has travelled _aim_slack more pixels (any move after the arrows).
var _is_aim_held:          bool = false
var _aim_slack:            float = 0.0
var _is_action_playing:    bool = false
var _under_cursor:         CombatEntity = null

var _log_lines: Array[String] = []

var _menu_stance: int = BattleSpriteScript.Stance.NEUTRAL  ## Ready pose the active character rests in
var _submenu_hovering: bool = false  ## A skill or weapon button is hovered
var _category_hover: int = -1  ## Top-level action currently hovered (-1 = none)


# =============================================================
# Public API
# =============================================================

## Begin combat. Inject all refs before calling this.
## walk_in_duration: seconds for the player walk-in animation (0 to skip).
## dungeon_modifiers: shrine buff/curse dict — keys "atk_mult", "def_mult", "gold_mult",
##   "hp_regen_pct", "mp_regen_pct". Omit or pass {} for no modifiers.
## The host scene should fire any intro camera moves in parallel.
func start(encounter_data: EncounterData, grid_inventories: Dictionary,
		walk_in_duration: float = 2.5, dungeon_modifiers: Dictionary = {}) -> void:
	_log_lines.clear()
	_encounter_data    = encounter_data
	_grid_inventories  = grid_inventories
	_dungeon_modifiers = dungeon_modifiers

	if not _encounter_data:
		push_error("[CombatOrchestrator] No encounter data!")
		return

	_connect_hud()
	EventBus.combat_started.emit(_encounter_data)

	var player_entities: Array = _build_player_entities()
	var enemy_entities: Array  = _build_enemy_entities()

	_apply_dungeon_modifiers(player_entities)

	_build_entity_bars(player_entities, enemy_entities)
	_build_entity_sprites(player_entities, enemy_entities, walk_in_duration > 0.01)

	_combat_manager = CombatManager.new()
	_combat_manager.turn_ready.connect(_on_turn_ready)
	_combat_manager.action_resolved.connect(_on_action_resolved)
	_combat_manager.combat_finished.connect(_on_combat_finished)
	_combat_manager.entity_died.connect(_on_entity_died)
	_combat_manager.counter_attacked.connect(_on_counter_attacked)
	_combat_manager.log_message.connect(_on_log_message)
	_combat_manager.status_ticked.connect(_on_status_ticked)

	_combat_manager.start_combat(_encounter_data, player_entities, enemy_entities)
	_refresh_all_ui()

	if walk_in_duration > 0.01:
		_walk_players_in(player_entities, walk_in_duration)
		_walk_enemies_in(enemy_entities, walk_in_duration)
		await get_tree().create_timer(walk_in_duration).timeout

	# Guard: combat may have ended during the walk-in (e.g. forced victory in tests).
	if is_instance_valid(self) and _combat_manager and _combat_manager.is_combat_active:
		_combat_manager.advance_turn()


func _connect_hud() -> void:
	if not hud:
		return
	var menu: CommandMenu = hud.menu
	if camera_config:
		menu.hero_at = camera_config.menu_hero_at
	menu.action_chosen.connect(_on_action_chosen)
	menu.category_selected.connect(_on_action_category_fwd)
	menu.weapon_attack_chosen.connect(_on_weapon_attack_chosen)
	menu.category_hovered.connect(_on_category_hovered)
	menu.category_unhovered.connect(_on_category_unhovered)
	menu.returned_to_root.connect(_on_menu_returned_to_root)
	menu.skill_hovered.connect(_on_skill_hovered)
	menu.weapon_hovered.connect(_on_weapon_hovered)
	menu.submenu_unhovered.connect(_on_submenu_unhovered)
	hud.turn_strip.entity_hovered.connect(_on_entity_bar_mouse_entered)
	hud.turn_strip.entity_unhovered.connect(_on_entity_bar_mouse_exited)
	hud.announce(_encounter_data.display_name, DesignTokens.ENEMY, ENCOUNTER_NAME_TIME)


# =============================================================
# Input
# =============================================================

func _input(event: InputEvent) -> void:
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion and motion.relative != Vector2.ZERO and _is_aim_held:
		_aim_slack -= motion.relative.length()
		if _aim_slack <= 0.0:
			_is_aim_held = false
			if _under_cursor and _under_cursor != _aimed:
				_point_with_mouse(_under_cursor)
	if _state == BattleState.INIT or _state == BattleState.ANIMATING:
		return
	var is_back: bool = (
		event.is_action_pressed("escape")
		or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT)
	)
	if not is_back:
		if _state == BattleState.TARGET_SELECT and _aim_with_keys(event):
			get_viewport().set_input_as_handled()
		return
	if _state == BattleState.TARGET_SELECT:
		_cancel_target_selection()
		get_viewport().set_input_as_handled()
	elif _state == BattleState.PLAYER_ACTION:
		if hud:
			hud.menu.go_back()
		get_viewport().set_input_as_handled()


## A click beside the models strikes the aimed one, which may have slid from under the cursor.
func _unhandled_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT or _aimed == null:
		return
	for i in range(2):  # a model under the cursor gets the click first, on the next physics frame
		await get_tree().physics_frame
	if _aimed:
		_on_sprite_clicked(_aimed)


## The arrows go from one valid target to the next, Enter strikes the aimed one.
func _aim_with_keys(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_accept"):
		if _aimed and not _get_targets_for_hover(_aimed).is_empty():
			_on_sprite_clicked(_aimed)
		else:
			_aim_next(1)
		return true
	if event.is_action_pressed("ui_right", true) or event.is_action_pressed("ui_down", true):
		_aim_next(1)
		return true
	if event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_up", true):
		_aim_next(-1)
		return true
	return false


func _aim_next(step: int) -> void:
	var targets: Array = _list_aimable()
	if targets.is_empty():
		return
	var index: int = targets.find(_aimed)
	index = posmod(index + step, targets.size()) if index >= 0 else 0
	_point_at_entity(targets[index])
	_hold_aim(0.0)


func _hold_aim(slack: float) -> void:
	_is_aim_held = true
	_aim_slack = slack


## Every fighter the pending action can be aimed at; only one when it reaches them all.
func _list_aimable() -> Array:
	if _pending_target_type == Enums.TargetType.SELF:
		return [_combat_manager.current_entity]
	var fighters: Array = _combat_manager.enemy_entities + _combat_manager.player_entities
	var aimable: Array = fighters.filter(func(fighter: CombatEntity) -> bool:
		return not _get_targets_for_hover(fighter).is_empty())
	if _pending_target_type in [Enums.TargetType.ALL_ENEMIES, Enums.TargetType.ALL_ALLIES]:
		return aimable.slice(0, 1)
	return aimable


# =============================================================
# Entity building
# =============================================================

func _build_player_entities() -> Array:
	var player_entities: Array = []
	if not GameManager.party:
		DebugLogger.log_warn("No party data available!", "CombatOrch")
		return player_entities
	for character_id in GameManager.party.squad:
		var char_data: CharacterData = GameManager.party.roster.get(character_id)
		if not char_data:
			DebugLogger.log_warn("Character '%s' not in roster" % character_id, "CombatOrch")
			continue
		var inv: GridInventory = _grid_inventories.get(character_id)
		var tree: PassiveTreeData = PassiveTreeDatabase.get_passive_tree()
		var passive_bonuses: Dictionary = GameManager.party.get_passive_bonuses(character_id, tree)
		var starting_hp: int = GameManager.party.get_current_hp(character_id)
		var starting_mp: int = GameManager.party.get_current_mp(character_id)
		var entity: CombatEntity = CombatEntity.from_character(char_data, inv, passive_bonuses, starting_hp, starting_mp)
		player_entities.append(entity)
	return player_entities


## Inject dungeon shrine modifiers into player entities and apply HP/MP regen.
func _apply_dungeon_modifiers(player_entities: Array) -> void:
	if _dungeon_modifiers.is_empty():
		return
	var hp_regen: float = _dungeon_modifiers.get("hp_regen_pct", 0.0)
	var mp_regen: float = _dungeon_modifiers.get("mp_regen_pct", 0.0)
	for i in range(player_entities.size()):
		var entity: CombatEntity = player_entities[i]
		entity.dungeon_modifiers = _dungeon_modifiers
		if hp_regen > 0.0:
			entity.current_hp = mini(entity.max_hp, entity.current_hp + int(entity.max_hp * hp_regen))
		if mp_regen > 0.0:
			entity.current_mp = mini(entity.max_mp, entity.current_mp + int(entity.max_mp * mp_regen))


func _build_enemy_entities() -> Array:
	var enemy_entities: Array = []
	for i in range(_encounter_data.enemies.size()):
		var e_data: EnemyData = _encounter_data.enemies[i]
		if not e_data:
			continue
		var entity: CombatEntity = CombatEntity.from_enemy(e_data)
		var count: int = 0
		for j in range(enemy_entities.size()):
			var existing: CombatEntity = enemy_entities[j]
			if existing.enemy_data and existing.enemy_data.id == e_data.id:
				count += 1
		if count > 0:
			entity.entity_name = "%s %s" % [e_data.display_name, _letter(count)]
		enemy_entities.append(entity)
	return enemy_entities


func _letter(index: int) -> String:
	return char(65 + index)


# =============================================================
# UI building
# =============================================================

func _build_entity_bars(players: Array, enemies: Array) -> void:
	_entity_bars.clear()
	if not hud:
		return
	hud.clear_plates()
	var fighters: Array = enemies + players
	for i in range(fighters.size()):
		var entity: CombatEntity = fighters[i]
		var plate: FighterPlate = hud.add_plate(entity)
		plate.gui_input.connect(_on_entity_bar_input.bind(entity))
		plate.mouse_entered.connect(_on_entity_bar_mouse_entered.bind(entity))
		plate.mouse_exited.connect(_on_entity_bar_mouse_exited.bind(entity))
		_entity_bars[entity] = plate


func _add_entity_sprite(entity: CombatEntity, slot_index: int, is_player: bool,
		walk_in: bool = false) -> void:
	if not battle_world:
		return
	var sprite: Node3D = BattleSpriteScene.instantiate()
	battle_world.add_child(sprite)

	var positions: Array[Vector3] = player_positions if is_player else enemy_positions
	var slot_offset: Vector3 = positions[slot_index % positions.size()]
	var final_pos: Vector3 = arena_center + slot_offset.rotated(Vector3.UP, arena_rotation_y)

	# Characters KO'd in an earlier fight lie at their slot from the start —
	# visible and targetable so single-target heals can revive them.
	if entity.is_dead:
		walk_in = false

	if walk_in:
		if is_player and slot_index < party_start_world_positions.size():
			# Spawn at the character's actual dungeon world position for a seamless transition.
			var start_world: Vector3 = party_start_world_positions[slot_index]
			start_world.y = arena_center.y  # normalise to arena floor height
			sprite.position = battle_world.to_local(start_world)
		else:
			# Default: walk in from the west for players, east for enemies.
			var entry_x: float = -8.0 if is_player else 8.0
			var entry_offset: Vector3 = Vector3(entry_x, 0, 0).rotated(Vector3.UP, arena_rotation_y)
			sprite.position = battle_world.to_local(final_pos + entry_offset)
	else:
		sprite.position = battle_world.to_local(final_pos)

	sprite.rotation.y = arena_rotation_y
	sprite.setup(entity)
	if entity.is_dead and sprite.has_method("show_ko_pose"):
		sprite.show_ko_pose()
	sprite.clicked.connect(_on_sprite_clicked)
	sprite.mouse_entered_sprite.connect(_on_entity_bar_mouse_entered)
	sprite.mouse_exited_sprite.connect(_on_entity_bar_mouse_exited)

	sprite.strike_started.connect(_on_strike_started.bind(entity))
	sprite.stepped.connect(_on_fighter_stepped.bind(entity))
	_entity_sprites[entity] = sprite
	_entity_slots[entity]   = slot_index


func _build_entity_sprites(players: Array, enemies: Array, do_walk_in: bool = false) -> void:
	var sprite_keys: Array = _entity_sprites.keys()
	for i in range(sprite_keys.size()):
		var old_sprite: Node3D = _entity_sprites[sprite_keys[i]]
		if is_instance_valid(old_sprite):
			old_sprite.queue_free()
	_entity_sprites.clear()
	_entity_slots.clear()

	for pi in range(players.size()):
		_add_entity_sprite(players[pi], pi, true, do_walk_in)
	for ei in range(enemies.size()):
		_add_entity_sprite(enemies[ei], ei, false, do_walk_in)


func _refresh_all_ui() -> void:
	if not hud:
		return
	var current: CombatEntity = _combat_manager.current_entity if _combat_manager else null
	var fighters: Array = _entity_bars.keys()
	for i in range(fighters.size()):
		var plate: FighterPlate = _entity_bars[fighters[i]]
		plate.refresh()
		plate.set_active(fighters[i] == current)
	if _combat_manager:
		hud.turn_strip.refresh(_combat_manager.get_turn_order(), current, _combat_manager.round_number + 1)


# =============================================================
# CombatManager callbacks
# =============================================================

func _on_turn_ready(entity: CombatEntity) -> void:
	var turn_sprite: Node3D = _entity_sprites.get(entity)
	if turn_sprite and turn_sprite.has_method("show_defend_indicator"):
		turn_sprite.show_defend_indicator(false)
	_refresh_all_ui()

	if entity.is_player:
		if entity.is_dead:
			_combat_manager.advance_turn()
			return
		_state = BattleState.PLAYER_ACTION
		DebugLogger.log_info("State -> PLAYER_ACTION: %s" % entity.entity_name, "CombatOrch")
		_category_hover = -1
		_submenu_hovering = false
		_menu_stance = BattleSpriteScript.Stance.NEUTRAL
		_set_active_stance(_menu_stance)
		player_turn_ready.emit(entity)
		if hud:
			hud.hide_deed()
			hud.menu.show_for_entity(entity, _encounter_data.can_flee)
	else:
		_state = BattleState.ENEMY_ACTION
		DebugLogger.log_info("State -> ENEMY_ACTION: %s" % entity.entity_name, "CombatOrch")
		enemy_turn_ready.emit(entity)
		if hud:
			hud.menu.hide_menu()
			hud.show_deed(entity, "")
		await get_tree().create_timer(ACTION_DELAY).timeout
		# Combat may have ended during the delay (DoT death, all enemies killed) —
		# a finished fight must not play another action or overwrite VICTORY/DEFEAT.
		if _combat_manager and _combat_manager.is_combat_active:
			_execute_enemy_turn(entity)


func _on_action_resolved(_results: Dictionary) -> void:
	# Revived allies stand back up.
	if _combat_manager:
		var players: Array = _combat_manager.player_entities
		for i in range(players.size()):
			var entity: CombatEntity = players[i]
			var sprite: Node3D = _entity_sprites.get(entity)
			if sprite and not entity.is_dead \
					and sprite.has_method("is_ko_posed") and sprite.is_ko_posed():
				sprite.call("stand_up")
	_refresh_all_ui()


func _on_combat_finished(victory: bool) -> void:
	_write_battle_log(victory)
	if hud:
		hud.menu.hide_menu()
		hud.hide_deed()

	_save_player_vitals(victory)

	var raw_gold: int = _combat_manager.gold_earned if _combat_manager else 0
	var gold_mult: float = _dungeon_modifiers.get("gold_mult", 1.0)
	var result: Dictionary = {
		"victory":         victory,
		"player_fled":     _combat_manager.player_fled if _combat_manager else false,
		"gold_earned":     int(raw_gold * gold_mult),
		"player_entities": _combat_manager.player_entities.duplicate() if _combat_manager else [],
		"enemy_entities":  _combat_manager.enemy_entities.duplicate() if _combat_manager else [],
		"encounter_data":  _encounter_data,
	}

	if victory:
		_state = BattleState.VICTORY
		DebugLogger.log_info("State -> VICTORY", "CombatOrch")
		var defeated_ids: Array = []
		var enemy_ents: Array = _combat_manager.enemy_entities
		for i in range(enemy_ents.size()):
			var entity: CombatEntity = enemy_ents[i]
			if entity.enemy_data:
				defeated_ids.append(entity.enemy_data.id)
		EventBus.combat_ended.emit(true, defeated_ids)
		GameManager.add_gold(_combat_manager.gold_earned)
		await _show_outcome("Victory!", DesignTokens.FLAME, VICTORY_DELAY)
		combat_finished.emit(result)
	elif _combat_manager and _combat_manager.player_fled:
		DebugLogger.log_info("Player fled", "CombatOrch")
		AudioManager.play_sfx("flee_success")
		EventBus.combat_ended.emit(false, [])
		combat_finished.emit(result)
	else:
		_state = BattleState.DEFEAT
		DebugLogger.log_info("State -> DEFEAT", "CombatOrch")
		EventBus.combat_ended.emit(false, [])
		await _show_outcome("Defeat", DesignTokens.INK, DEFEAT_DELAY)
		combat_finished.emit(result)


## The word comes after the last blow, and the fight closes once the attacker is back.
func _show_outcome(word: String, color: Color, delay: float) -> void:
	await get_tree().create_timer(LAST_BLOW_TIME).timeout
	if hud:
		hud.announce(word, color)
	await get_tree().create_timer(delay).timeout
	if _is_action_playing:
		await _action_played


func _on_entity_died(entity: CombatEntity) -> void:
	if entity != _countered:  # that one is heard falling after the counter-attack
		_play_death_sounds(entity)
	var sprite: Node3D = _entity_sprites.get(entity)
	if sprite:
		if entity.is_player and sprite.has_method("show_ko_pose"):
			# Players stay visible lying on the ground — revivable by heals.
			sprite.show_ko_pose()
		else:
			sprite.play_death_animation()
			await sprite.animation_finished
	_refresh_all_ui()


func _on_log_message(text: String, color: Color) -> void:
	if hud:
		hud.fight_log.add_message(text, color)
	_log_lines.append(text)


func _on_status_ticked(entity: CombatEntity, damage: int, status_name: String) -> void:
	DebugLogger.log_info("Status tick: %s %d dmg from %s" % [entity.entity_name, damage, status_name], "CombatOrch")
	_spawn_popup_at_entity(entity, damage, Enums.PopupType.DAMAGE)
	var sprite: Node3D = _entity_sprites.get(entity)
	if sprite:
		sprite.play_hurt_animation()
		await sprite.animation_finished
	_refresh_all_ui()


# =============================================================
# Player input & target selection
# =============================================================

func _on_action_category_fwd(action_type: int) -> void:
	var active_entity: CombatEntity = _combat_manager.current_entity if _combat_manager else null
	_category_hover = -1
	_menu_stance = _stance_for_category(action_type)
	_set_active_stance(_menu_stance)
	action_category_selected.emit(action_type, active_entity)


# =============================================================
# Menu browsing: camera preview signals and ready poses
# =============================================================

func get_active_entity() -> CombatEntity:
	## The entity whose turn it is (null before the first turn).
	return _combat_manager.current_entity if _combat_manager else null


func _on_category_hovered(action_type: int) -> void:
	if _state != BattleState.PLAYER_ACTION or action_type == _category_hover:
		return
	_category_hover = action_type
	_set_active_stance(_stance_for_category(action_type))
	action_category_hovered.emit(action_type, get_active_entity())


func _on_category_unhovered(action_type: int) -> void:
	if action_type != _category_hover:
		return
	_category_hover = -1
	action_category_unhovered.emit(action_type)
	# Deferred: moving straight to the next button hovers it in the same frame
	_restore_menu_stance.call_deferred()


func _on_menu_returned_to_root() -> void:
	# Emitted by a menu that is still open while a target is chosen: leave it cleanly
	if _state == BattleState.TARGET_SELECT:
		_exit_target_selection()
	if _state != BattleState.PLAYER_ACTION:
		return
	_submenu_hovering = false
	_menu_stance = BattleSpriteScript.Stance.NEUTRAL
	_set_active_stance(_menu_stance)
	action_menu_returned.emit(get_active_entity())


func _on_skill_hovered(skill: SkillData) -> void:
	if _state == BattleState.PLAYER_ACTION:
		_submenu_hovering = true
		_set_active_stance(_stance_for_skill(skill))


func _on_weapon_hovered(weapon: ItemData) -> void:
	if _state == BattleState.PLAYER_ACTION:
		_submenu_hovering = true
		_set_active_stance(_stance_for_weapon(weapon))


func _on_submenu_unhovered() -> void:
	_submenu_hovering = false
	_restore_menu_stance.call_deferred()


func _restore_menu_stance() -> void:
	if _state == BattleState.PLAYER_ACTION and not _submenu_hovering and _category_hover == -1:
		_set_active_stance(_menu_stance)


func _set_active_stance(stance: int) -> void:
	var entity: CombatEntity = get_active_entity()
	if not entity or not entity.is_player:
		return
	var sprite: Node3D = _entity_sprites.get(entity)
	if sprite and sprite.has_method("set_stance"):
		sprite.set_stance(stance)


func _stance_for_category(action_type: int) -> int:
	match action_type:
		Enums.CombatAction.ATTACK:
			var entity: CombatEntity = get_active_entity()
			var weapons: Array = entity.get_equipped_weapons() if entity else []
			return _stance_for_weapon(weapons[0] if weapons.size() > 0 else null)
		Enums.CombatAction.SKILL:
			return BattleSpriteScript.Stance.SPELL
		Enums.CombatAction.DEFEND:
			return BattleSpriteScript.Stance.GUARD
	return BattleSpriteScript.Stance.NEUTRAL


func _stance_for_weapon(weapon: ItemData) -> int:
	if not weapon:
		return BattleSpriteScript.Stance.MELEE
	match weapon.category:
		Enums.EquipmentCategory.BOW:
			return BattleSpriteScript.Stance.BOW
		Enums.EquipmentCategory.STAFF:
			return BattleSpriteScript.Stance.SPELL
		Enums.EquipmentCategory.SHIELD:
			return BattleSpriteScript.Stance.GUARD
	return BattleSpriteScript.Stance.MELEE


func _stance_for_skill(skill: SkillData) -> int:
	## Physical skills keep the weapon in hand, the rest use mage hands.
	if skill and skill.physical_scaling > skill.magical_scaling:
		return _stance_for_category(Enums.CombatAction.ATTACK)
	return BattleSpriteScript.Stance.SPELL


func _on_weapon_attack_chosen(weapon: ItemData) -> void:
	_pending_weapon = weapon
	_on_action_chosen(Enums.CombatAction.ATTACK, null, Enums.TargetType.SINGLE_ENEMY, null)


func _on_action_chosen(action_type: int, skill: SkillData, target_type: int,
		item: ItemData) -> void:
	if _state == BattleState.TARGET_SELECT:
		_exit_target_selection()
	if _state != BattleState.PLAYER_ACTION:
		return

	match action_type:
		Enums.CombatAction.DEFEND:
			if hud:
				hud.menu.hide_menu()
			_combat_manager.execute_defend(_combat_manager.current_entity)
			AudioManager.play_sfx("defend_stance")
			var def_sprite: Node3D = _entity_sprites.get(_combat_manager.current_entity)
			if def_sprite:
				def_sprite.play_defend_animation()
				await def_sprite.animation_finished
				def_sprite.show_defend_indicator(true)
			_advance_after_action()

		Enums.CombatAction.FLEE:
			if hud:
				hud.menu.hide_menu()
			_combat_manager.execute_flee()

		Enums.CombatAction.ATTACK:
			_pending_action_type  = action_type
			_pending_skill        = null
			_pending_target_type  = target_type
			_pending_item         = null
			_enter_target_selection()

		Enums.CombatAction.SKILL:
			if skill:
				_pending_action_type = action_type
				_pending_skill       = skill
				_pending_target_type = target_type
				_pending_item        = null
				_enter_target_selection()

		Enums.CombatAction.ITEM:
			if skill:
				_pending_action_type = action_type
				_pending_skill       = skill
				_pending_target_type = target_type
				_pending_item        = item
				_enter_target_selection()


func _enter_target_selection() -> void:
	_state = BattleState.TARGET_SELECT
	_category_hover = -1
	if _pending_skill and _pending_action_type == Enums.CombatAction.SKILL:
		_menu_stance = _stance_for_skill(_pending_skill)
	elif _pending_action_type == Enums.CombatAction.ATTACK:
		_menu_stance = _stance_for_weapon(_pending_weapon) if _pending_weapon else _stance_for_category(Enums.CombatAction.ATTACK)
	_set_active_stance(_menu_stance)
	target_selection_started.emit(get_active_entity(), _pending_target_type)
	if hud:
		hud.menu.show_selection_info(_describe_pending_action())


func _drop_aim() -> void:
	_is_aim_held = false
	if _aimed:
		_highlight_entity_all(_aimed, false)
		_aimed = null


func _describe_pending_action() -> String:
	if _pending_item:
		return _pending_item.display_name
	if _pending_skill:
		return _pending_skill.display_name
	return _pending_weapon.display_name if _pending_weapon else "Attack"


func _exit_target_selection() -> void:
	_drop_aim()
	_clear_target_highlights()
	_clear_pending_action()
	_state = BattleState.PLAYER_ACTION


func _cancel_target_selection() -> void:
	_exit_target_selection()
	if hud and _combat_manager:
		hud.menu.show_for_entity(_combat_manager.current_entity, _encounter_data.can_flee)
	_on_menu_returned_to_root()


func _clear_pending_action() -> void:
	_pending_action_type = -1
	_pending_skill       = null
	_pending_target_type = -1
	_pending_item        = null


func _on_entity_bar_input(event: InputEvent, entity: CombatEntity) -> void:
	if _state != BattleState.TARGET_SELECT:
		return
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var targets: Array = _get_targets_for_hover(entity)
	if targets.is_empty():
		return
	_execute_player_action(targets)


func _on_sprite_clicked(entity: CombatEntity) -> void:
	if _state != BattleState.TARGET_SELECT:
		return
	var struck: CombatEntity = _aimed if _is_aim_held and _aimed else entity
	var targets: Array = _get_targets_for_hover(struck)
	if targets.is_empty():
		return
	_execute_player_action(targets)


func _on_entity_bar_mouse_entered(entity: CombatEntity) -> void:
	_under_cursor = entity
	if not _is_aim_held:
		_point_with_mouse(entity)


func _on_entity_bar_mouse_exited(entity: CombatEntity) -> void:
	if _under_cursor == entity:
		_under_cursor = null
	if not _is_aim_held:
		_leave_entity(entity)


func _point_with_mouse(entity: CombatEntity) -> void:
	_point_at_entity(entity)
	if _state == BattleState.TARGET_SELECT and not _get_targets_for_hover(entity).is_empty():
		_hold_aim(AIM_SLACK)


func _point_at_entity(entity: CombatEntity) -> void:
	if _aimed and _aimed != entity:
		_highlight_entity_all(_aimed, false)
	_highlight_entity_all(entity, true)
	if _state == BattleState.TARGET_SELECT:
		_aimed = entity
		_update_target_highlights(entity)


## A valid target stays aimed at when the cursor leaves it, until another one is pointed at.
func _leave_entity(entity: CombatEntity) -> void:
	if _state == BattleState.TARGET_SELECT and _aimed \
			and (_aimed != entity or not _get_targets_for_hover(entity).is_empty()):
		return
	_highlight_entity_all(entity, false)
	if _state == BattleState.TARGET_SELECT:
		_aimed = null
		_clear_target_highlights()


func _highlight_entity_all(entity: CombatEntity, active: bool) -> void:
	if not entity:
		return
	var plate: FighterPlate = _entity_bars.get(entity)
	if plate:
		plate.set_highlight(FighterPlate.HighlightType.PRIMARY if active else FighterPlate.HighlightType.NONE)
	var sprite: Node3D = _entity_sprites.get(entity)
	if sprite and _state == BattleState.TARGET_SELECT:  # the models only glow while a target is chosen
		sprite.set_outline(active and not _get_targets_for_hover(entity).is_empty())
	if hud:
		hud.turn_strip.highlight_entity(entity, active)


func _get_targets_for_hover(hovered_entity: CombatEntity) -> Array:
	# Dead allies stay targetable for single-target skills (heals revive them).
	if hovered_entity.is_dead and _pending_target_type != Enums.TargetType.SINGLE_ALLY:
		return []
	match _pending_target_type:
		Enums.TargetType.SINGLE_ENEMY:
			if not hovered_entity.is_player:
				return [hovered_entity]
			return []
		Enums.TargetType.SINGLE_ALLY:
			if hovered_entity.is_player:
				return [hovered_entity]
			return []
		Enums.TargetType.SELF:
			return [_combat_manager.current_entity]
		Enums.TargetType.ALL_ENEMIES:
			if not hovered_entity.is_player:
				return _combat_manager.get_alive_enemies()
			return []
		Enums.TargetType.ALL_ALLIES:
			if hovered_entity.is_player:
				return _combat_manager.get_alive_players()
			return []
		_:
			return []


func _update_target_highlights(hovered_entity: CombatEntity) -> void:
	_clear_target_highlights()
	if hud:
		hud.turn_strip.highlight_entity(hovered_entity, true)
	var targets: Array = _get_targets_for_hover(hovered_entity)
	if targets.is_empty():
		_set_entity_highlight(hovered_entity, FighterPlate.HighlightType.INVALID, false)
		return
	for i in range(targets.size()):
		var target: CombatEntity    = targets[i]
		var is_primary: bool        = (target == hovered_entity)
		var hl_type: FighterPlate.HighlightType = FighterPlate.HighlightType.PRIMARY \
			if is_primary else FighterPlate.HighlightType.SECONDARY
		_set_entity_highlight(target, hl_type, is_primary)


func _clear_target_highlights() -> void:
	if hud:
		hud.turn_strip.clear_highlights()
	var keys: Array = _entity_bars.keys()
	for i in range(keys.size()):
		var entity: CombatEntity   = keys[i]
		_set_entity_highlight(entity, FighterPlate.HighlightType.NONE, false)


func _set_entity_highlight(entity: CombatEntity, highlight_type: FighterPlate.HighlightType,
		sprite_active: bool) -> void:
	var plate: FighterPlate = _entity_bars.get(entity)
	if plate:
		plate.set_highlight(highlight_type)
	var sprite: Node3D = _entity_sprites.get(entity)
	if sprite:
		sprite.set_highlight(sprite_active)


# =============================================================
# Player action execution
# =============================================================

func _execute_player_action(targets: Array) -> void:
	_drop_aim()
	_clear_target_highlights()
	if hud:
		hud.menu.hide_menu()
	_state = BattleState.ANIMATING
	_is_action_playing = true

	var source: CombatEntity = _combat_manager.current_entity

	var strikes: int = 1
	if _pending_skill and _pending_skill.has_meta("multi_strike_count"):
		strikes = mini(_pending_skill.get_meta("multi_strike_count"), source.get_equipped_weapons().size())
	_strike_weapons = []  # a skill swings the first weapon carried
	if strikes > 1:
		_strike_weapons = source.get_equipped_weapons().slice(0, strikes)
	elif _pending_action_type == Enums.CombatAction.ATTACK:
		_strike_weapons = [_pending_weapon]
	var attacker_sprite: Node3D = _entity_sprites.get(source)
	var cinematic: AttackCinematic = _start_rush(source, targets, _pending_action_type, _pending_skill, strikes)
	if cinematic:
		await attacker_sprite.attack_hit
	else:
		await _play_from_place(source, targets, _pending_action_type, _pending_skill)

	var result: Dictionary
	match _pending_action_type:
		Enums.CombatAction.ATTACK:
			if not targets.is_empty():
				result = _combat_manager.execute_attack(source, targets[0], _pending_weapon)
				_spawn_damage_popup(targets[0], result)
				var splash_results: Array = result.get("splash_results", [])
				for s_r in splash_results:
					var splash_result: Dictionary = {"actual_damage": s_r.damage, "is_crit": s_r.is_crit}
					_spawn_damage_popup(s_r.target, splash_result)
					if s_r.damage > 0:
						_play_hurt_voice(s_r.target)
				_spawn_vfx_on_targets(targets, Enums.SkillVFX.SLASH, Color.WHITE, result.get("is_crit", false))
				_play_blow_sounds(source, _pending_weapon, targets[0], result)
				await _play_target_reactions(targets, result)
				_pending_weapon = null

		Enums.CombatAction.SKILL:
			if _pending_skill:
				if _pending_skill.has_meta("multi_strike_count"):
					var weapons: Array = source.get_equipped_weapons()
					for wi in range(strikes):
						var weapon: ItemData = weapons[wi]
						result = _combat_manager.execute_attack(source, targets[0], weapon)
						_spawn_damage_popup(targets[0], result)
						_spawn_vfx_on_targets(targets, Enums.SkillVFX.SLASH, Color.WHITE, result.get("is_crit", false))
						_play_blow_sounds(source, weapon, targets[0], result)
						await _play_target_reactions(targets, result)
						if targets[0].is_dead:
							if cinematic:
								attacker_sprite.stop_striking()
							break
						if wi < strikes - 1:
							if cinematic:
								await attacker_sprite.attack_hit
							else:
								await get_tree().create_timer(0.3).timeout
				else:
					result = _combat_manager.execute_skill(source, _pending_skill, targets)
					_spawn_popups_for_results(result)
					_spawn_skill_vfx(targets, _pending_skill, result)
					_play_skill_hit_sounds(source, _pending_skill, result)
					await _play_target_reactions_from_results(result)

		Enums.CombatAction.ITEM:
			if _pending_skill:
				result = _combat_manager.execute_skill(source, _pending_skill, targets)
				_spawn_popups_for_results(result)
				_spawn_skill_vfx(targets, _pending_skill, result)
				_play_skill_hit_sounds(source, _pending_skill, result)
				await _play_target_reactions_from_results(result)
				if _pending_item and source.grid_inventory and source.character_data:
					var char_id: String = source.character_data.id
					var placed_items: Array = source.grid_inventory.get_all_placed_items()
					for j in range(placed_items.size()):
						var placed: GridInventory.PlacedItem = placed_items[j]
						if placed.item_data == _pending_item:
							source.grid_inventory.remove_item(placed)
							EventBus.item_removed.emit(char_id, _pending_item, placed.grid_position)
							EventBus.inventory_changed.emit(char_id)
							break

	await _end_action_shots(attacker_sprite, cinematic)

	_clear_pending_action()
	_advance_after_action()


# =============================================================
# Enemy turn
# =============================================================

func _execute_enemy_turn(entity: CombatEntity) -> void:
	var alive_players: Array = _combat_manager.get_alive_players()
	var decision: Dictionary = EnemyAI.choose_action(entity, alive_players)

	_state = BattleState.ANIMATING
	_is_action_playing = true
	var action_type: int  = decision.action
	var skill: SkillData  = decision.skill
	var targets: Array    = decision.targets
	if hud and action_type != Enums.CombatAction.ATTACK:
		hud.show_deed(entity, skill.display_name if skill else "Defend")

	var enemy_sprite: Node3D = _entity_sprites.get(entity)
	var cinematic: AttackCinematic = _start_rush(entity, targets, action_type, skill)
	if cinematic:
		await enemy_sprite.attack_hit
	elif action_type == Enums.CombatAction.DEFEND:
		# Defend has no attack shots: still frame the enemy instead of the last impact
		await _shot_windup(entity)
	else:
		await _play_from_place(entity, targets, action_type, skill)

	var result: Dictionary
	match action_type:
		Enums.CombatAction.ATTACK:
			if not targets.is_empty():
				result = _combat_manager.execute_attack(entity, targets[0])
				_spawn_damage_popup(targets[0], result)
				var hit_vfx: int = Enums.SkillVFX.SLASH if _is_melee(entity, action_type, skill) \
						else Enums.SkillVFX.DARK
				_spawn_vfx_on_targets(targets, hit_vfx, Color.WHITE, result.get("is_crit", false))
				_play_blow_sounds(entity, null, targets[0], result)
				await _play_target_reactions(targets, result)

		Enums.CombatAction.SKILL:
			if skill:
				result = _combat_manager.execute_skill(entity, skill, targets)
				_spawn_popups_for_results(result)
				_spawn_skill_vfx(targets, skill, result)
				_play_skill_hit_sounds(entity, skill, result)
				await _play_target_reactions_from_results(result)

		Enums.CombatAction.DEFEND:
			AudioManager.play_sfx("defend_stance")
			if enemy_sprite:
				enemy_sprite.play_defend_animation()
				await enemy_sprite.animation_finished
				enemy_sprite.show_defend_indicator(true)
			_combat_manager.execute_defend(entity)

	if action_type != Enums.CombatAction.DEFEND:
		await _end_action_shots(enemy_sprite, cinematic)
	_advance_after_action()


# =============================================================
# Melee rush and actions played from one's place
# =============================================================

## Blows that need contact: basic attacks, and physical skills on one enemy. Enemies whose
## basic attack is magical strike from their place.
func _is_melee(source: CombatEntity, action_type: int, skill: SkillData) -> bool:
	if action_type == Enums.CombatAction.ATTACK:
		return source.is_player or source.enemy_data == null \
				or source.enemy_data.damage_type != Enums.DamageType.MAGICAL
	if action_type != Enums.CombatAction.SKILL or skill == null or skill.target_type != Enums.TargetType.SINGLE_ENEMY:
		return false
	return skill.has_meta("multi_strike_count") \
			or (skill.physical_scaling > skill.magical_scaling and not skill.has_projectile)


## Sends the attacker to its target under the cinematic camera; the damage lands on its
## attack_hit. Null when the action is played from the attacker's place.
func _start_rush(source: CombatEntity, targets: Array, action_type: int, skill: SkillData,
		strikes: int = 1) -> AttackCinematic:
	var attacker: Node3D = _entity_sprites.get(source)
	if attacker == null or popup_camera == null or targets.is_empty() or strikes < 1 \
			or not _is_melee(source, action_type, skill) or not attacker.can_rush_attack():
		return null
	var target: Node3D = _entity_sprites.get(targets[0])
	if target == null:
		return null
	cinematic_camera_started.emit()
	var cinematic := AttackCinematic.new()
	add_child(cinematic)
	var others: Array = _entity_sprites.values().filter(
		func(sprite: Node3D) -> bool: return sprite != attacker and sprite != target)
	cinematic.start(popup_camera, attacker, target, others)
	attacker.rush_attack(target, strikes)
	return cinematic


## Windup, projectiles, then the shot on the targets, without leaving one's place.
func _play_from_place(source: CombatEntity, targets: Array, action_type: int, skill: SkillData) -> void:
	var sprite: Node3D = _entity_sprites.get(source)
	if sprite:
		await _shot_windup(source)
		if _is_magical_action(action_type, skill):
			sprite.play_cast_animation()
		else:
			sprite.play_attack_animation(_is_weapon_swung(action_type, skill))
		await sprite.animation_finished
	if action_type == Enums.CombatAction.ATTACK:
		if not _is_melee(source, action_type, skill):
			_shot_travel(source)
			await _fire_projectiles(source, targets, Enums.SkillVFX.DARK, Color.WHITE)
	elif skill and _skill_fires_projectile(skill):
		_shot_travel(source)
		var vfx_type: int = skill.vfx_type if skill.vfx_type != Enums.SkillVFX.NONE else Enums.SkillVFX.FIRE
		await _fire_projectiles(source, targets, vfx_type, skill.vfx_color)
	_shot_impact(targets)


func _end_action_shots(attacker: Node3D, cinematic: AttackCinematic) -> void:
	if cinematic == null:
		await _shot_hold()
		return
	if attacker.is_rushing():
		await attacker.animation_finished
	cinematic.stop()


# =============================================================
# Action camera sequence
# =============================================================

func _sequence_enabled(source: CombatEntity = null) -> bool:
	if camera_config == null or not camera_config.action_sequence_enabled:
		return false
	if source and not source.is_player and not camera_config.enemy_turns_use_sequence:
		return false
	return true


func _skill_fires_projectile(skill: SkillData) -> bool:
	## Skills with has_projectile, or magical damage skills (auto-detected as ranged).
	if skill.has_projectile:
		return true
	return skill.magical_scaling > 0.0 and skill.has_damage()


func _shot_windup(source: CombatEntity) -> void:
	## Player: shot on the attacker, short lead before the animation.
	## Enemy: hard cut to a side view showing attacker and targets, held briefly.
	if not _sequence_enabled(source):
		return
	if source.is_player:
		action_shot_requested.emit("windup", source, false, false)
		if camera_config.windup_lead > 0.0:
			await get_tree().create_timer(camera_config.windup_lead).timeout
	else:
		action_shot_requested.emit("travel", source, true, true)
		if camera_config.enemy_windup_hold > 0.0:
			await get_tree().create_timer(camera_config.enemy_windup_hold).timeout


func _shot_travel(source: CombatEntity) -> void:
	if _sequence_enabled(source):
		action_shot_requested.emit("travel", source, not source.is_player, false)


func _shot_impact(targets: Array) -> void:
	## Cut to the target(s) when the hit lands; nothing if they are all down already.
	if not _sequence_enabled(get_active_entity()):
		return
	var alive: Array = targets.filter(func(t: CombatEntity) -> bool: return not t.is_dead)
	if alive.is_empty():
		return
	var first: CombatEntity = alive[0]
	if alive.size() > 1:
		action_shot_requested.emit("impact_area", null, first.is_player, false)
	else:
		action_shot_requested.emit("impact", first, first.is_player, false)


func _shot_hold() -> void:
	## Keep the impact shot on screen before the next turn moves the camera.
	if _sequence_enabled(get_active_entity()) and camera_config.impact_hold > 0.0:
		await get_tree().create_timer(camera_config.impact_hold).timeout


# =============================================================
# Flow control
# =============================================================

func _advance_after_action() -> void:
	_is_action_playing = false
	_action_played.emit()
	_refresh_all_ui()
	if _combat_manager and _combat_manager.is_combat_active:
		await get_tree().create_timer(ACTION_DELAY).timeout
		if _combat_manager and _combat_manager.is_combat_active:
			_combat_manager.advance_turn()


# =============================================================
# Animation helpers
# =============================================================

func _is_magical_action(action_type: int, skill: SkillData) -> bool:
	if action_type != Enums.CombatAction.SKILL and action_type != Enums.CombatAction.ITEM:
		return false
	if not skill:
		return false
	if skill.magical_scaling > skill.physical_scaling:
		return true
	if skill.heal_amount > 0 or skill.heal_percent > 0.0:
		return true
	return false


## False for a war cry or a spell without scaling: nothing is struck, whatever clip is played.
func _is_weapon_swung(action_type: int, skill: SkillData) -> bool:
	return action_type == Enums.CombatAction.ATTACK or skill == null \
			or skill.physical_scaling > 0.0 or skill.has_meta("multi_strike_count")


func _play_hurt_animation_for(target: CombatEntity, dmg: int) -> void:
	if dmg <= 0:
		return
	var sprite: Node3D = _entity_sprites.get(target)
	if sprite and not target.is_dead:
		sprite.play_hurt_animation()
		await sprite.animation_finished


func _play_target_reactions(targets: Array, result: Dictionary) -> void:
	if targets.is_empty():
		return
	var target: CombatEntity = targets[0]
	var dmg: int = result.get("damage", result.get("actual_damage", 0))
	await _play_hurt_animation_for(target, dmg)


func _play_target_reactions_from_results(result: Dictionary) -> void:
	var target_results: Array = result.get("target_results", [])
	for i in range(target_results.size()):
		var target_result: Dictionary = target_results[i]
		var target: CombatEntity      = target_result.target
		var dmg: int = target_result.get("damage", target_result.get("actual_damage", 0))
		await _play_hurt_animation_for(target, dmg)


func _walk_enemies_in(enemies: Array, duration: float) -> void:
	var walk_duration: float = duration
	for ei in range(enemies.size()):
		var entity: CombatEntity = enemies[ei]
		var sprite: Node3D       = _entity_sprites.get(entity)
		if not sprite:
			continue
		var slot_offset: Vector3  = enemy_positions[ei % enemy_positions.size()]
		var final_world: Vector3  = arena_center + slot_offset.rotated(Vector3.UP, arena_rotation_y)
		var final_local: Vector3  = battle_world.to_local(final_world) if battle_world else final_world
		var delay: float          = ei * 0.15
		var char_walk_time: float = maxf(walk_duration - delay, 0.5)
		sprite.set_walking(true)
		var tween: Tween = create_tween()
		if delay > 0.0:
			tween.tween_interval(delay)
		tween.tween_property(sprite, "position", final_local, char_walk_time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		tween.tween_callback(sprite.set_walking.bind(false))


func _walk_players_in(players: Array, duration: float) -> void:
	var walk_duration: float = duration
	for pi in range(players.size()):
		var entity: CombatEntity = players[pi]
		var sprite: Node3D       = _entity_sprites.get(entity)
		if not sprite:
			continue
		var slot_offset: Vector3 = player_positions[pi % player_positions.size()]
		var final_world: Vector3 = arena_center + slot_offset.rotated(Vector3.UP, arena_rotation_y)
		var final_local: Vector3 = battle_world.to_local(final_world) if battle_world else final_world
		var delay: float         = pi * 0.15
		var char_walk_time: float = maxf(walk_duration - delay, 0.5)
		sprite.set_walking(true)
		var tween: Tween = create_tween()
		if delay > 0.0:
			tween.tween_interval(delay)
		tween.tween_property(sprite, "position", final_local, char_walk_time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		tween.tween_callback(sprite.set_walking.bind(false))


# =============================================================
# VFX helpers
# =============================================================

func _spawn_vfx_on_targets(targets: Array, vfx_type: int, color: Color,
		is_crit: bool) -> void:
	for i in range(targets.size()):
		var target: CombatEntity = targets[i]
		var sprite: Node3D       = _entity_sprites.get(target)
		if sprite and is_instance_valid(sprite) and battle_world:
			var vfx_pos: Vector3 = sprite.global_position + Vector3(0, 1.0, 0)
			BattleVFX.spawn_at(battle_world, vfx_pos, vfx_type, color)
	if is_crit:
		camera_shake_requested.emit(0.2, 0.3)


func _spawn_skill_vfx(targets: Array, skill: SkillData, result: Dictionary) -> void:
	var vfx_type: int = skill.vfx_type
	if vfx_type == 0:
		if skill.heal_amount > 0 or skill.heal_percent > 0.0:
			vfx_type = 9
		elif skill.magical_scaling > 0.0:
			vfx_type = 5
		elif skill.physical_scaling >= 1.3:
			vfx_type = 2
		elif skill.physical_scaling > 0.0:
			vfx_type = 1
	_spawn_vfx_on_targets(targets, vfx_type, skill.vfx_color, false)
	AudioManager.play_sfx_for_vfx(vfx_type)
	var has_crit: bool     = false
	var target_results: Array = result.get("target_results", [])
	for i in range(target_results.size()):
		if target_results[i].get("is_crit", false):
			has_crit = true
			break
	if skill.screen_shake or has_crit:
		camera_shake_requested.emit(0.2 if skill.screen_shake else 0.15, 0.3)


# =============================================================
# Sounds of the blows (BlowSounds, FighterSounds)
# =============================================================

func _on_strike_started(lead: float, attacker: CombatEntity) -> void:
	var weapon: ItemData = _strike_weapons.pop_front() if attacker.is_player and not _strike_weapons.is_empty() else null
	AudioManager.play_swing(attacker, weapon, lead)


func _on_fighter_stepped(entity: CombatEntity) -> void:
	if not FighterSounds.has_steps(entity):
		return
	var floor_kind: StringName = Footsteps.STONE
	if battle_world and battle_world.has_method("floor_kind_at"):
		floor_kind = battle_world.floor_kind_at((_entity_sprites[entity] as Node3D).global_position)
	AudioManager.play_step(floor_kind, true)


## A basic attack or one strike lands: the weapon, what it hits, and the voice of the target.
func _play_blow_sounds(source: CombatEntity, weapon: ItemData, target: CombatEntity,
		result: Dictionary) -> void:
	if result.get("actual_damage", 0) <= 0:
		AudioManager.play_sfx("miss_dodge")
		return
	if result.get("is_crit", false):
		AudioManager.play_sfx("critical_hit")
	if _is_melee(source, Enums.CombatAction.ATTACK, null):
		AudioManager.play_blow(source, weapon, target)
	else:
		AudioManager.play_sfx("projectile_impact")
	_play_hurt_voice(target)


## A skill has its own sound: over it, what the targets are made of when it is a physical
## blow (the first one: all are hit at once), and their voices.
func _play_skill_hit_sounds(source: CombatEntity, skill: SkillData, result: Dictionary) -> void:
	var needs_blow: bool = skill.physical_scaling > skill.magical_scaling
	var target_results: Array = result.get("target_results", [])
	for i in range(target_results.size()):
		if target_results[i].get("damage", target_results[i].get("actual_damage", 0)) <= 0:
			continue
		var target: CombatEntity = target_results[i].target
		if needs_blow:
			AudioManager.play_blow(source, null, target)
			needs_blow = false
		_play_hurt_voice(target)


## The counter-attack is resolved with the attack: it is heard just after it.
func _on_counter_attacked(defender: CombatEntity, attacker: CombatEntity, result: Dictionary) -> void:
	_countered = attacker
	AudioManager.play_swing(defender, null, COUNTER_DELAY)
	await get_tree().create_timer(COUNTER_DELAY).timeout
	_countered = null
	_play_blow_sounds(defender, null, attacker, result)
	if attacker.is_dead:
		_play_death_sounds(attacker)


func _play_death_sounds(entity: CombatEntity) -> void:
	AudioManager.play_sfx("death_ko")
	AudioManager.play_voice(entity, true)


## The one that falls has its own cry (_play_death_sounds).
func _play_hurt_voice(target: CombatEntity) -> void:
	if not target.is_dead:
		AudioManager.play_voice(target)


func _fire_projectiles(source: CombatEntity, targets: Array, vfx_type: int, color: Color) -> void:
	if not battle_world:
		return

	var source_sprite: Node3D = _entity_sprites.get(source)
	if not source_sprite or not is_instance_valid(source_sprite):
		return

	AudioManager.play_sfx("projectile_launch")
	var from_pos: Vector3 = source_sprite.global_position + Vector3(0, 1.0, 0)

	var max_flight: float = 0.0
	for i in range(targets.size()):
		var target_sprite: Node3D = _entity_sprites.get(targets[i])
		if target_sprite and is_instance_valid(target_sprite):
			var to_pos: Vector3 = target_sprite.global_position + Vector3(0, 1.0, 0)
			var flight: float   = BattleVFX.spawn_projectile(battle_world, from_pos, to_pos, vfx_type, color)
			if flight > max_flight:
				max_flight = flight

	if max_flight > 0.0:
		await get_tree().create_timer(max_flight).timeout


# =============================================================
# Damage popups
# =============================================================

func _spawn_popups_for_results(result: Dictionary) -> void:
	var target_results: Array = result.get("target_results", [])
	for i in range(target_results.size()):
		var target_result: Dictionary = target_results[i]
		_spawn_damage_popup(target_result.target, target_result)


func _spawn_damage_popup(target: CombatEntity, result: Dictionary) -> void:
	if not _entity_bars.has(target):
		return
	var amount: int = result.get("damage", result.get("actual_damage", result.get("heal", 0)))
	var popup_type: Enums.PopupType = Enums.PopupType.DAMAGE
	if result.has("heal"):
		popup_type = Enums.PopupType.HEAL
	elif result.get("defended", false):
		popup_type = Enums.PopupType.BLOCKED
	elif result.get("is_crit", false):
		popup_type = Enums.PopupType.CRIT
	_spawn_popup_at_entity(target, amount, popup_type)


func _spawn_popup_at_entity(entity: CombatEntity, amount: int,
		popup_type: Enums.PopupType) -> void:
	if not hud:
		return
	var popup: Label = DamagePopupScene.instantiate()
	hud.popup_layer.add_child(popup)

	var sprite: Node3D = _entity_sprites.get(entity)
	var seen_from: Camera3D = view_camera if view_camera else popup_camera
	if sprite and is_instance_valid(sprite) and seen_from:
		popup.pin_to(seen_from, sprite.global_position + Vector3(0, 1.0, 0),
			popup_viewport_offset + Vector2(randf_range(-20, 20), -40))
	elif _entity_bars.has(entity):
		var plate: FighterPlate = _entity_bars[entity]
		popup.place_at(plate.get_global_center() + Vector2(randf_range(-20, 20), -10))
	else:
		popup.queue_free()
		return

	popup.setup(amount, popup_type)


# =============================================================
# Vitals persistence
# =============================================================

func _save_player_vitals(_victory: bool = false) -> void:
	if not _combat_manager or not GameManager.party:
		return
	for i in range(_combat_manager.player_entities.size()):
		var entity: CombatEntity = _combat_manager.player_entities[i]
		if entity.character_data:
			var char_id: String = entity.character_data.id
			var tree: PassiveTreeData = PassiveTreeDatabase.get_passive_tree()
			GameManager.party.set_current_hp(char_id, entity.current_hp, tree)
			GameManager.party.set_current_mp(char_id, entity.current_mp, tree)


# =============================================================
# Battle log
# =============================================================

## Free all battle sprites from battle_world. Called by the host (or bridge) after
## combat_finished is emitted so sprites don't leak in the dungeon room.
func cleanup_sprites() -> void:
	var sprite_keys: Array = _entity_sprites.keys()
	for i in range(sprite_keys.size()):
		# Use untyped var: assigning a freed object to a typed Node3D throws in Godot 4.
		var raw = _entity_sprites[sprite_keys[i]]
		if is_instance_valid(raw):
			raw.queue_free()
	_entity_sprites.clear()
	_entity_slots.clear()


func _write_battle_log(victory: bool) -> void:
	var encounter_name: String = _encounter_data.display_name if _encounter_data else "Unknown"
	var result_str: String     = "VICTORY" if victory else "DEFEAT"
	var path: String           = ProjectSettings.globalize_path(BATTLE_LOG_PATH)
	var file: FileAccess       = FileAccess.open(path, FileAccess.WRITE)
	if not file:
		DebugLogger.log_warn("Could not write battle log to %s" % path, "CombatOrch")
		return
	file.store_line("=== BATTLE LOG: %s ===" % encounter_name)
	file.store_line("=== %s ===" % result_str)
	file.store_line("")
	for line in _log_lines:
		file.store_line(line)
	file.store_line("")
	file.store_line("=== END ===")
	file.close()
