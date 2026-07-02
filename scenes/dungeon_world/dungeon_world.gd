extends Node3D
## Root scene for the 3D isometric dungeon world.
## Loads DungeonData, spawns RoomInstance nodes on a grid, reveals rooms as the player enters.
## Hub launches via SceneManager.push_scene with {dungeon_id, quest_id} data dict.
## For F6 testing: set debug_dungeon_id in the editor and run the scene directly.

const _RoomInstance        = preload("res://scenes/dungeon_world/room_instance.tscn")
const _DungeonCombatBridge = preload("res://scenes/dungeon_world/dungeon_combat_bridge.gd")
const _LootGen             = preload("res://scripts/systems/loot/loot_generator.gd")
const _RoomPanel           = preload("res://scenes/dungeon_world/dungeon_room_panel.gd")
const _CACHE_LOOT_TABLE    = preload("res://data/loot_tables/loot_dungeon_cache.tres")
const _VAULT_LOOT_TABLE    = preload("res://data/loot_tables/loot_dungeon_vault.tres")

const ROOM_SIZE       := 24.0
const CAM_OFFSET      := Vector3(28.87, 28.87, 28.87)
const INTERACT_RADIUS := 5.0

## Shrine blessing pool. Each entry: {key, value, text}.
## "key" maps to a _dungeon_modifiers dict key.
const SHRINE_BLESSINGS := [
	{"key": "atk_mult",     "value": 1.20, "text": "Your weapons gleam with power.\n+20% Attack for this dungeon."},
	{"key": "def_mult",     "value": 1.20, "text": "A shield of light surrounds you.\n+20% Defense for this dungeon."},
	{"key": "gold_mult",    "value": 1.50, "text": "Your purse shimmers with gold.\n+50% Gold from battles."},
	{"key": "hp_regen_pct", "value": 0.15, "text": "Vitality flows through you.\n+15% HP restored at each combat start."},
	{"key": "mp_regen_pct", "value": 0.15, "text": "Magic surges within you.\n+15% MP restored at each combat start."},
	]
## Shrine curse pool.
const SHRINE_CURSES := [
	{"key": "atk_mult",  "value": 0.85, "text": "Your strength wavers.\n-15% Attack for this dungeon."},
	{"key": "def_mult",  "value": 0.85, "text": "You feel exposed.\n-15% Defense for this dungeon."},
	{"key": "gold_mult", "value": 0.70, "text": "Your gold turns to dust.\n-30% Gold from battles."},
	]

@export var debug_dungeon_id: String = "test_all_rooms"

static var _wall_shader_param_registered: bool = false

@onready var _camera:        Camera3D        = $Camera3D
@onready var _player:        CharacterBody3D = $DungeonPlayer
@onready var _minimap:       Control         = $DungeonMinimapLayer/DungeonMinimap
@onready var _minimap_layer: CanvasLayer     = $DungeonMinimapLayer

var _dungeon_data:       DungeonData = null
var _current_room_id:   String      = ""
var _prev_room_id:      String      = ""
var _room_nodes:        Dictionary  = {}
var _room_grid:         Node3D      = null
var _cleared_rooms:     Dictionary  = {}  # room_id → true (combat cleared or one-time room used)
var _room_loot:         Dictionary  = {}  # room_id → Array[ItemData] (generated once, emptied on take)
var _combat_bridge:      Node        = null
var _room_panel:         Node        = null  # active dungeon_room_panel instance
var _in_loot_transition: bool        = false
var _interact_prompt:    Label       = null
var _prompt_visible:     bool        = false
## Shrine modifiers active for this dungeon run. Passed to every combat via the bridge.
var _dungeon_modifiers: Dictionary  = {
	"atk_mult":     1.0,
	"def_mult":     1.0,
	"gold_mult":    1.0,
	"hp_regen_pct": 0.0,
	"mp_regen_pct": 0.0,
}
## Pending RoomData for challenge fight — set before panel opens, consumed on accept.
var _pending_challenge_rd: RoomData = null


func _ready() -> void:
	_setup_camera()
	_setup_environment()
	_setup_interact_prompt()
	if not debug_dungeon_id.is_empty():
		if not GameManager.party:
			GameManager.new_game()
		_player.refresh_visuals()
		_load_dungeon(debug_dungeon_id)


func receive_data(data: Dictionary) -> void:
	var dungeon_id: String = str(data.get("dungeon_id", ""))
	if dungeon_id.is_empty():
		# Returning from a pushed scene (loot, shop, blacksmith, dialogue…).
		if _in_loot_transition:
			_in_loot_transition = false
			_camera.position = _player.position + CAM_OFFSET
		# Re-enable player input regardless of what we returned from.
		if _player:
			_player.set_process_input(true)
			_player.set_physics_process(true)
		return
	_clear_rooms()
	_load_dungeon(dungeon_id)


func _process(delta: float) -> void:
	if not _combat_bridge and not _in_loot_transition and not _room_panel:
		var target: Vector3 = _player.position + CAM_OFFSET
		_camera.position = _camera.position.lerp(target, 10.0 * delta)
	_check_room_entry()
	_check_interact_prompt()
	RenderingServer.global_shader_parameter_set("dungeon_player_pos", _player.global_position)


func _unhandled_input(event: InputEvent) -> void:
	if _combat_bridge or _room_panel or _in_loot_transition:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E and _prompt_visible:
			_try_interact()


# =============================================================
# Setup
# =============================================================

func _setup_interact_prompt() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_interact_prompt = Label.new()
	_interact_prompt.text = "[ E ]  Interact"
	_interact_prompt.add_theme_font_size_override("font_size", 20)
	_interact_prompt.add_theme_color_override("font_color", Color(1.0, 1.0, 0.85))
	_interact_prompt.set_anchor(SIDE_LEFT,   0.5)
	_interact_prompt.set_anchor(SIDE_RIGHT,  0.5)
	_interact_prompt.set_anchor(SIDE_TOP,    1.0)
	_interact_prompt.set_anchor(SIDE_BOTTOM, 1.0)
	_interact_prompt.set_offset(SIDE_LEFT,   -120.0)
	_interact_prompt.set_offset(SIDE_RIGHT,   120.0)
	_interact_prompt.set_offset(SIDE_TOP,    -70.0)
	_interact_prompt.set_offset(SIDE_BOTTOM, -40.0)
	_interact_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_interact_prompt.visible = false
	layer.add_child(_interact_prompt)


func _check_interact_prompt() -> void:
	if _combat_bridge or _room_panel or _in_loot_transition:
		_set_prompt_visible(false)
		return
	var room_node = _room_nodes.get(_current_room_id)
	if not room_node or not room_node.has_interactable():
		_set_prompt_visible(false)
		return
	var dist: float = _player.global_position.distance_to(
		room_node.interactable_world_position())
	_set_prompt_visible(dist <= INTERACT_RADIUS)


func _set_prompt_visible(show: bool) -> void:
	if _prompt_visible == show:
		return
	_prompt_visible = show
	if _interact_prompt:
		_interact_prompt.visible = show


func _try_interact() -> void:
	var rd: RoomData = _find_room(_current_room_id)
	if not rd:
		return
	match rd.room_type:
		Enums.RoomType.CHALLENGE:
			if not _cleared_rooms.has(rd.id) and not rd.encounter_id.is_empty():
				_open_challenge_panel(rd)
		Enums.RoomType.REST:
			if not _cleared_rooms.has(rd.id):
				_open_rest_panel(rd)
		Enums.RoomType.CURE:
			if not _cleared_rooms.has(rd.id):
				_open_cure_panel(rd)
		Enums.RoomType.SHRINE:
			if not _cleared_rooms.has(rd.id):
				_open_shrine_panel(rd)
		Enums.RoomType.VAULT:
			_open_vault_panel(rd)
		Enums.RoomType.ITEM_DEAL:
			_open_item_deal_panel(rd)
		Enums.RoomType.CACHE:
			_open_cache_panel(rd)
		Enums.RoomType.PASSAGE:
			if not rd.passage_target_room_id.is_empty():
				_open_passage_panel(rd)
		Enums.RoomType.SHOP, Enums.RoomType.NPC:
			_open_npc_panel(rd)
		Enums.RoomType.EVENT:
			pass  # events fire via the event system, not panels


func _setup_camera() -> void:
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 24.0
	_camera.rotation_degrees = Vector3(-35.264, 45.0, 0.0)
	_camera.position = CAM_OFFSET
	_camera.make_current()


func _setup_environment() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.03, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.30, 0.40)
	env.ambient_light_energy = 2.5
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	if not _wall_shader_param_registered:
		RenderingServer.global_shader_parameter_add(
			"dungeon_player_pos", RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3.ZERO
		)
		_wall_shader_param_registered = true


# =============================================================
# Dungeon loading
# =============================================================

func _load_dungeon(dungeon_id: String) -> void:
	var raw: Resource = DungeonManager.get_dungeon_data(dungeon_id)
	_dungeon_data = raw as DungeonData
	if not _dungeon_data:
		push_error("[DungeonWorld] DungeonData not found: %s" % dungeon_id)
		return
	_spawn_rooms(_dungeon_data)
	var entry_pos: Vector3 = _room_world_pos(_dungeon_data.entry_room_id)
	_current_room_id = _dungeon_data.entry_room_id
	_reveal_room(_dungeon_data.entry_room_id)
	_player.position = entry_pos + Vector3(0.0, 1.0, 0.0)
	_camera.position = entry_pos + CAM_OFFSET
	_minimap.setup(_dungeon_data)
	_minimap.reveal_room(_dungeon_data.entry_room_id)
	_minimap.set_current_room(_dungeon_data.entry_room_id)


func _spawn_rooms(dungeon_data: DungeonData) -> void:
	_room_grid = Node3D.new()
	_room_grid.name = "RoomGrid"
	add_child(_room_grid)
	for i in range(dungeon_data.rooms.size()):
		var room_data: RoomData = dungeon_data.rooms[i]
		var inst: Node3D = _RoomInstance.instantiate()
		inst.position = Vector3(
			room_data.grid_position.x * ROOM_SIZE,
			0.0,
			room_data.grid_position.y * ROOM_SIZE
		)
		_room_grid.add_child(inst)
		inst.setup(room_data)
		_room_nodes[room_data.id] = inst


func _reveal_room(room_id: String) -> void:
	if _room_nodes.has(room_id):
		_room_nodes[room_id].reveal()


func _room_world_pos(room_id: String) -> Vector3:
	if not _dungeon_data:
		return Vector3.ZERO
	for i in range(_dungeon_data.rooms.size()):
		var rd: RoomData = _dungeon_data.rooms[i]
		if rd.id == room_id:
			return Vector3(rd.grid_position.x * ROOM_SIZE, 0.0, rd.grid_position.y * ROOM_SIZE)
	return Vector3.ZERO


func _find_room(room_id: String) -> RoomData:
	if not _dungeon_data:
		return null
	for i in range(_dungeon_data.rooms.size()):
		if _dungeon_data.rooms[i].id == room_id:
			return _dungeon_data.rooms[i]
	return null


# =============================================================
# Room entry detection
# =============================================================

func _check_room_entry() -> void:
	if not _dungeon_data or _combat_bridge or _room_panel:
		return
	var px: float   = _player.position.x
	var pz: float   = _player.position.z
	var half: float = ROOM_SIZE * 0.5
	for i in range(_dungeon_data.rooms.size()):
		var rd: RoomData = _dungeon_data.rooms[i]
		var cx: float = rd.grid_position.x * ROOM_SIZE
		var cz: float = rd.grid_position.y * ROOM_SIZE
		if abs(px - cx) < half and abs(pz - cz) < half:
			if rd.id != _current_room_id:
				_prev_room_id    = _current_room_id
				_current_room_id = rd.id
				_reveal_room(rd.id)
				_minimap.reveal_room(rd.id)
				_minimap.set_current_room(rd.id)
				_on_room_entered(rd)
			return


func _on_room_entered(rd: RoomData) -> void:
	# COMBAT/BOSS auto-trigger on entry; EXIT prompts on entry (it has no prop).
	# All other interactable rooms wait for the player to approach and press E.
	if rd.room_type == Enums.RoomType.COMBAT or rd.room_type == Enums.RoomType.BOSS:
		if not _cleared_rooms.has(rd.id) and not rd.encounter_id.is_empty():
			_start_dungeon_combat(rd)
	elif rd.room_type == Enums.RoomType.EXIT:
		_open_exit_panel()


# =============================================================
# Combat
# =============================================================

func _start_dungeon_combat(rd: RoomData) -> void:
	var room_node: Node3D = _room_nodes.get(rd.id) as Node3D
	if not room_node:
		push_error("[DungeonWorld] Room node not found for combat: %s" % rd.id)
		return
	_combat_bridge = _DungeonCombatBridge.new()
	add_child(_combat_bridge)
	_combat_bridge.room_node        = room_node
	_combat_bridge.dungeon_camera   = _camera
	_combat_bridge.dungeon_player   = _player
	_combat_bridge.minimap_layer    = _minimap_layer
	_combat_bridge.entry_rotation_y = _get_entry_rotation_y(_prev_room_id, rd.id)
	_combat_bridge.dungeon_modifiers = _dungeon_modifiers
	_combat_bridge.combat_ended.connect(_on_combat_ended.bind(rd.id))
	_combat_bridge.start(rd.encounter_id)


func _on_combat_ended(result: Dictionary, room_id: String) -> void:
	var victory: bool = result.get("victory", false)
	DebugLogger.log_info("Combat ended — room: %s, victory: %s" % [room_id, victory], "DungeonWorld")
	if victory:
		_cleared_rooms[room_id] = true
		_minimap.set_room_used(room_id)
	if _combat_bridge and is_instance_valid(_combat_bridge):
		_combat_bridge.queue_free()
	_combat_bridge = null

	if not victory:
		_camera.position = _player.position + CAM_OFFSET
		return

	# Restore the camera size + rotation once the loot screen signals it is fully visible.
	# This hides the snap behind the loot overlay so the player never sees it.
	var nav_size: float   = float(result.get("_nav_cam_size",     24.0))
	var nav_rot:  Vector3 = result.get("_nav_cam_rotation", _camera.rotation_degrees)
	EventBus.loot_screen_shown.connect(
		func() -> void:
			_camera.size             = nav_size
			_camera.rotation_degrees = nav_rot,
		CONNECT_ONE_SHOT
	)

	_in_loot_transition = true
	var enc_data: EncounterData = result.get("encounter_data") as EncounterData
	var loot: Array = _LootGen.generate_loot(enc_data, result.get("enemy_entities", []))
	var loot_data: Dictionary = {
		"loot":               loot,
		"gold":               result.get("gold_earned", 0),
		"source":             "dungeon",
		"loot_grid_template": enc_data.loot_grid_template if enc_data else null,
	}
	SceneManager.push_scene("res://scenes/loot/loot.tscn", loot_data)


# =============================================================
# Special room panels
# =============================================================

func _open_panel(panel: Node) -> void:
	_room_panel = panel
	if _player:
		_player.set_process_input(false)
		_player.set_physics_process(false)
	panel.closed.connect(_on_room_panel_closed)


func _on_room_panel_closed(action: String, payload: Variant) -> void:
	_room_panel = null
	if _player:
		_player.set_process_input(true)
		_player.set_physics_process(true)
	_dispatch_panel_action(action, payload)


func _dispatch_panel_action(action: String, payload: Variant) -> void:
	match action:
		"rest":        _do_rest()
		"cure":        _do_cure()
		"shrine":      _do_shrine()
		"vault_open":  _do_vault_open()
		"deal_buy":    _do_deal_buy(payload)
		"npc_select":  _do_npc_select(payload as String)
		"exit_leave":  _do_exit_leave()
		"challenge_fight": _do_challenge_fight()
		"cache_loot":  _do_cache_loot()
		"passage_travel": _do_passage_travel()


# --- REST ---

func _open_rest_panel(rd: RoomData) -> void:
	var panel: Node = _RoomPanel.new()
	panel.set_meta("room_id", rd.id)
	add_child(panel)  # _ready runs, builds UI
	panel.show_rest(rd.display_name, rd.heal_percent)
	_open_panel(panel)


func _do_rest() -> void:
	if not GameManager.party:
		return
	# Read heal_percent from the room data — the panel is already freed and
	# nulled by the time this dispatch runs, so panel meta is unreachable here.
	var room_id: String = _get_current_special_room_id()
	var rest_rd: RoomData = _find_room(room_id)
	var heal_pct: float = rest_rd.heal_percent if rest_rd else 0.5
	_cleared_rooms[room_id] = true
	_minimap.set_room_used(room_id)
	for char_id in GameManager.party.squad:
		var char_data: CharacterData = GameManager.party.roster.get(char_id)
		if not char_data:
			continue
		var cur: int = GameManager.party.get_current_hp(char_id)
		var gain: int = int(char_data.max_hp * heal_pct)
		GameManager.party.set_current_hp(char_id, mini(char_data.max_hp, cur + gain))


# --- CURE ---

func _open_cure_panel(rd: RoomData) -> void:
	var panel: Node = _RoomPanel.new()
	panel.set_meta("room_id", rd.id)
	add_child(panel)
	panel.show_cure(rd.display_name)
	_open_panel(panel)


## Resets curse-type entries in a dungeon modifiers dict to their neutral values
## (mutates it). Curses are "*_mult" values below 1.0 or negative regen values.
## Returns the keys that were cured. Static so unit tests can exercise it directly.
static func remove_curse_modifiers(mods: Dictionary) -> Array:
	var cured: Array = []
	var keys: Array = mods.keys()
	for i in range(keys.size()):
		var key: String = keys[i]
		var value: float = float(mods[key])
		if key.ends_with("_mult"):
			if value < 1.0:
				mods[key] = 1.0
				cured.append(key)
		elif value < 0.0:
			mods[key] = 0.0
			cured.append(key)
	return cured


func _do_cure() -> void:
	var cured: Array = remove_curse_modifiers(_dungeon_modifiers)
	if cured.is_empty():
		# Nothing to cleanse — don't consume the room's one use.
		_show_info_panel("The basin is still",
			"The waters remain clear and calm.\nNo curse afflicts your party.")
		return
	var room_id: String = _get_current_special_room_id()
	_cleared_rooms[room_id] = true
	_minimap.set_room_used(room_id)
	var plural: String = "curse" if cured.size() == 1 else "curses"
	_show_info_panel("The waters stir...",
		"A cleansing wave washes over the party.\n%d %s lifted." % [cured.size(), plural])


# --- SHRINE ---

func _open_shrine_panel(rd: RoomData) -> void:
	var panel: Node = _RoomPanel.new()
	panel.set_meta("room_id", rd.id)
	add_child(panel)
	panel.show_shrine(rd.display_name)
	_open_panel(panel)


func _do_shrine() -> void:
	var room_id: String = _get_current_special_room_id()
	_cleared_rooms[room_id] = true
	_minimap.set_room_used(room_id)
	var effect: Dictionary
	if randf() < 0.70:
		effect = SHRINE_BLESSINGS[randi() % SHRINE_BLESSINGS.size()]
	else:
		effect = SHRINE_CURSES[randi() % SHRINE_CURSES.size()]
	_dungeon_modifiers[effect["key"]] = float(effect["value"])
	_show_info_panel("The shrine responds...", effect["text"])


## Opens a title + description panel with a single Continue button.
func _show_info_panel(title: String, desc: String) -> void:
	var panel: Node = _RoomPanel.new()
	add_child(panel)
	panel.show_info(title, desc)
	_open_panel(panel)


# --- VAULT ---

var _vault_rd: RoomData = null

func _open_vault_panel(rd: RoomData) -> void:
	_vault_rd = rd
	if not _room_loot.has(rd.id):
		_room_loot[rd.id] = _LootGen.roll_table(_VAULT_LOOT_TABLE)
	var loot: Array = _room_loot[rd.id]
	var has_key: bool = rd.vault_key_flag.is_empty() or GameManager.has_flag(rd.vault_key_flag)
	var panel: Node = _RoomPanel.new()
	add_child(panel)
	panel.show_vault(rd.display_name, has_key, loot.is_empty())
	_open_panel(panel)


func _do_vault_open() -> void:
	if not _vault_rd:
		return
	var loot: Array = _room_loot.get(_vault_rd.id, [])
	_room_loot[_vault_rd.id] = []
	_minimap.set_room_used(_vault_rd.id)
	var loot_data: Dictionary = {
		"loot":               loot,
		"gold":               0,
		"source":             "dungeon",
		"loot_grid_template": null,
	}
	_in_loot_transition = true
	SceneManager.push_scene("res://scenes/loot/loot.tscn", loot_data)
	_vault_rd = null


# --- ITEM DEAL ---

var _active_deals: Array = []  # Array of DungeonDealData
var _deal_room_id: String = ""

func _open_item_deal_panel(rd: RoomData) -> void:
	_deal_room_id = rd.id
	_active_deals.clear()
	if not rd.deal_entries.is_empty():
		_active_deals.assign(rd.deal_entries)
	var gold: int   = GameManager.gold
	var stash: Array = GameManager.party.stash if GameManager.party else []
	var display_deals: Array = []
	for i in range(_active_deals.size()):
		var deal: DungeonDealData = _active_deals[i]
		display_deals.append({
			"item_name":       _deal_item_display_name(deal.offered_item_id),
			"cost_label":      _deal_cost_label(deal),
			"index":           i,
			"affordable":      is_deal_payable(deal, gold, stash),
			"needs_char_pick": deal.cost_type == Enums.DealCostType.STAT,
		})
	var panel: Node = _RoomPanel.new()
	add_child(panel)
	panel.show_item_deal(rd.display_name, display_deals, _squad_display_names())
	_open_panel(panel)


func _deal_cost_label(deal: DungeonDealData) -> String:
	match deal.cost_type:
		Enums.DealCostType.GOLD:
			return "%d G" % deal.gold_cost
		Enums.DealCostType.ITEM_TYPE:
			return "1 %s" % Enums.get_item_type_short_name(deal.required_item_type)
		Enums.DealCostType.STAT:
			return "-%d %s" % [deal.stat_reduction, Enums.get_stat_name(deal.stat_to_reduce)]
	return "?"


## True if the given gold/stash can pay the deal's cost. Static for unit testing.
## STAT costs are always payable — the price is a permanent stat reduction.
static func is_deal_payable(deal: DungeonDealData, gold: int, stash: Array) -> bool:
	match deal.cost_type:
		Enums.DealCostType.GOLD:
			return gold >= deal.gold_cost
		Enums.DealCostType.ITEM_TYPE:
			for i in range(stash.size()):
				var item = stash[i]
				if item and item.item_type == deal.required_item_type:
					return true
			return false
		Enums.DealCostType.STAT:
			return true
	return false


## payload: {index: int, char_idx: int} from the panel's Sign button.
## char_idx selects which squad member pays a STAT cost.
func _do_deal_buy(payload: Variant) -> void:
	var idx: int      = -1
	var char_idx: int = 0
	if payload is Dictionary:
		idx      = int(payload.get("index", -1))
		char_idx = int(payload.get("char_idx", 0))
	elif payload is int:
		idx = payload
	if idx < 0 or idx >= _active_deals.size() or not GameManager.party:
		return
	var deal: DungeonDealData = _active_deals[idx]
	if not is_deal_payable(deal, GameManager.gold, GameManager.party.stash):
		_show_info_panel("The figure shakes its head", "\"You cannot pay this price.\"")
		return
	match deal.cost_type:
		Enums.DealCostType.GOLD:
			GameManager.add_gold(-deal.gold_cost)
		Enums.DealCostType.ITEM_TYPE:
			_consume_stash_item_of_type(deal.required_item_type)
		Enums.DealCostType.STAT:
			_apply_stat_reduction(deal.stat_to_reduce, deal.stat_reduction, char_idx)
	_give_deal_item(deal.offered_item_id)
	_show_info_panel("The bargain is struck",
		"%s slips into your stash.\nThe contract burns away." % _deal_item_display_name(deal.offered_item_id))


## Resolves an item id to its display name for the deal panel; falls back to the id.
func _deal_item_display_name(item_id: String) -> String:
	if ItemDatabase.has_item(item_id):
		var item: ItemData = ItemDatabase.get_item(item_id)
		if item and not item.display_name.is_empty():
			return item.display_name
	return item_id


## Display names of the current squad, in squad order (for the STAT-cost picker).
func _squad_display_names() -> Array:
	var names: Array = []
	if not GameManager.party:
		return names
	for i in range(GameManager.party.squad.size()):
		var char_id: String = GameManager.party.squad[i]
		var cd: CharacterData = GameManager.party.roster.get(char_id)
		names.append(cd.display_name if cd else char_id)
	return names


func _give_deal_item(item_id: String) -> void:
	if item_id.is_empty() or not GameManager.party:
		return
	var item: ItemData = ItemDatabase.get_item(item_id)
	if not item:
		push_error("[DungeonWorld] Deal item not found in ItemDatabase: %s" % item_id)
		return
	# Duplicate so stash mutations (rotation, merging) never touch the database instance.
	var copy: ItemData = item.duplicate() as ItemData
	if not GameManager.party.add_to_stash(copy):
		GameManager.party.force_add_to_stash(copy)


func _consume_stash_item_of_type(item_type: Enums.ItemType) -> bool:
	if not GameManager.party:
		return false
	for i in range(GameManager.party.stash.size()):
		var item = GameManager.party.stash[i]
		if item and item.item_type == item_type:
			GameManager.party.stash.remove_at(i)
			return true
	return false


func _apply_stat_reduction(stat: Enums.Stat, amount: int, char_idx: int) -> void:
	if not GameManager.party or GameManager.party.squad.is_empty():
		return
	var safe_idx: int = clampi(char_idx, 0, GameManager.party.squad.size() - 1)
	var char_id: String = GameManager.party.squad[safe_idx]
	var char_data: CharacterData = GameManager.party.roster.get(char_id)
	if not char_data:
		return
	match stat:
		Enums.Stat.MAX_HP:      char_data.max_hp      = maxi(1, char_data.max_hp      - amount)
		Enums.Stat.MAX_MP:      char_data.max_mp      = maxi(0, char_data.max_mp      - amount)
		Enums.Stat.SPEED:       char_data.speed       = maxi(1, char_data.speed       - amount)
		Enums.Stat.LUCK:        char_data.luck        = maxi(0, char_data.luck        - amount)
		Enums.Stat.PHYSICAL_ATTACK:   char_data.physical_attack   = maxi(1, char_data.physical_attack   - amount)
		Enums.Stat.PHYSICAL_DEFENSE:  char_data.physical_defense  = maxi(0, char_data.physical_defense  - amount)
		Enums.Stat.MAGICAL_ATTACK:    char_data.magical_attack    = maxi(1, char_data.magical_attack    - amount)
		Enums.Stat.MAGICAL_DEFENSE:   char_data.magical_defense   = maxi(0, char_data.magical_defense   - amount)


# --- EXIT ---

## True when every BOSS room in `rooms` is in `cleared` (or there is no boss).
## Static for unit testing.
static func is_boss_defeated(rooms: Array, cleared: Dictionary) -> bool:
	for i in range(rooms.size()):
		var rd: RoomData = rooms[i]
		if rd.room_type == Enums.RoomType.BOSS and not cleared.has(rd.id):
			return false
	return true


func _open_exit_panel() -> void:
	var rooms: Array = _dungeon_data.rooms if _dungeon_data else []
	var can_leave: bool = is_boss_defeated(rooms, _cleared_rooms)
	DebugLogger.log_info("Exit check — cleared rooms: %s, can leave: %s"
		% [str(_cleared_rooms.keys()), can_leave], "DungeonWorld")
	var panel: Node = _RoomPanel.new()
	add_child(panel)
	panel.show_exit(can_leave)
	_open_panel(panel)


func _do_exit_leave() -> void:
	SceneManager.pop_scene()


# --- CHALLENGE ---

func _open_challenge_panel(rd: RoomData) -> void:
	_pending_challenge_rd = rd
	var panel: Node = _RoomPanel.new()
	add_child(panel)
	panel.show_challenge(rd.display_name, rd.first_visit_description)
	_open_panel(panel)


func _do_challenge_fight() -> void:
	if not _pending_challenge_rd:
		return
	var rd: RoomData = _pending_challenge_rd
	_pending_challenge_rd = null
	_start_dungeon_combat(rd)


# --- CACHE ---

func _open_cache_panel(rd: RoomData) -> void:
	if not _room_loot.has(rd.id):
		_room_loot[rd.id] = _LootGen.roll_table(_CACHE_LOOT_TABLE)
	var loot: Array = _room_loot[rd.id]
	var panel: Node = _RoomPanel.new()
	panel.set_meta("room_id", rd.id)
	add_child(panel)
	panel.show_cache(rd.display_name, loot.is_empty())
	_open_panel(panel)


func _do_cache_loot() -> void:
	var room_id: String = _get_current_special_room_id()
	var loot: Array = _room_loot.get(room_id, [])
	_room_loot[room_id] = []
	_minimap.set_room_used(room_id)
	var loot_data: Dictionary = {
		"loot":               loot,
		"gold":               0,
		"source":             "dungeon",
		"loot_grid_template": null,
	}
	_in_loot_transition = true
	SceneManager.push_scene("res://scenes/loot/loot.tscn", loot_data)


# --- PASSAGE ---

var _passage_target_id: String = ""

func _open_passage_panel(rd: RoomData) -> void:
	_passage_target_id = rd.passage_target_room_id
	var target_rd: RoomData = _find_room(rd.passage_target_room_id)
	var target_name: String = target_rd.display_name if target_rd else rd.passage_target_room_id
	var panel: Node = _RoomPanel.new()
	add_child(panel)
	panel.show_passage(rd.display_name, target_name)
	_open_panel(panel)


func _do_passage_travel() -> void:
	if _passage_target_id.is_empty():
		return
	var target_pos: Vector3 = _room_world_pos(_passage_target_id)
	if target_pos == Vector3.ZERO and _passage_target_id != _dungeon_data.entry_room_id:
		push_error("[DungeonWorld] Passage target room not found: %s" % _passage_target_id)
		_passage_target_id = ""
		return
	_reveal_room(_passage_target_id)
	_minimap.reveal_room(_passage_target_id)
	_player.position = target_pos + Vector3(0.0, 1.0, 0.0)
	_current_room_id = _passage_target_id
	_minimap.set_current_room(_passage_target_id)
	_camera.position = target_pos + CAM_OFFSET
	_passage_target_id = ""


# --- NPC ---

var _npc_panel_rd: RoomData = null

func _open_npc_panel(rd: RoomData) -> void:
	_npc_panel_rd = rd
	var npc_list: Array = []
	for i in range(rd.npc_ids.size()):
		var npc_id: String = rd.npc_ids[i]
		var npc_data: NpcData = NpcDatabase.get_npc(npc_id) if NpcDatabase.has_npc(npc_id) else null
		var name: String = npc_data.display_name if npc_data else npc_id
		npc_list.append({"id": npc_id, "display_name": name})
	var panel: Node = _RoomPanel.new()
	add_child(panel)
	panel.show_npc(rd.display_name, npc_list)
	_open_panel(panel)


func _do_npc_select(npc_id: String) -> void:
	if npc_id.is_empty():
		return
	var npc_data: NpcData = NpcDatabase.get_npc(npc_id) if NpcDatabase.has_npc(npc_id) else null
	if not npc_data:
		push_error("[DungeonWorld] NPC not found: %s" % npc_id)
		return
	# Open the NPC's service scene based on role.
	var role: int = npc_data.role as int
	match role:
		Enums.NpcRole.SHOPKEEPER:
			SceneManager.push_scene("res://scenes/shop/shop_ui.tscn", {"shop_id": npc_data.shop_id})
		Enums.NpcRole.CRAFTSMAN:
			SceneManager.push_scene("res://scenes/crafting/crafting_ui.tscn", {"station_id": "blacksmith"})
		_:
			# GENERIC / QUEST_GIVER / PARTY_MANAGER / unknown: open first conversation.
			if not npc_data.conversations.is_empty():
				SceneManager.push_scene("res://scenes/dialogue/dialogue_ui.tscn",
					{"npc_id": npc_id, "dialogue_tree": npc_data.conversations[0]})


# =============================================================
# Helpers
# =============================================================

func _get_current_special_room_id() -> String:
	return _current_room_id


func _get_room_grid(room_id: String) -> Vector2i:
	if not _dungeon_data:
		return Vector2i.ZERO
	for i in range(_dungeon_data.rooms.size()):
		if _dungeon_data.rooms[i].id == room_id:
			return _dungeon_data.rooms[i].grid_position
	return Vector2i.ZERO


func _get_entry_rotation_y(from_id: String, to_id: String) -> float:
	var from_g: Vector2i = _get_room_grid(from_id)
	var to_g:   Vector2i = _get_room_grid(to_id)
	var dx: int = to_g.x - from_g.x
	var dz: int = to_g.y - from_g.y
	if dx == 0 and dz == 0:
		return 0.0
	if abs(dx) >= abs(dz):
		return 0.0 if dx > 0 else PI
	else:
		return PI / 2.0 if dz > 0 else -PI / 2.0


func _clear_rooms() -> void:
	_dungeon_data    = null
	_current_room_id = ""
	_room_nodes.clear()
	_cleared_rooms.clear()
	_room_loot.clear()
	_dungeon_modifiers = {
		"atk_mult": 1.0, "def_mult": 1.0, "gold_mult": 1.0,
		"hp_regen_pct": 0.0, "mp_regen_pct": 0.0,
	}
	if _combat_bridge and is_instance_valid(_combat_bridge):
		_combat_bridge.queue_free()
	_combat_bridge = null
	if _room_panel and is_instance_valid(_room_panel):
		_room_panel.queue_free()
	_room_panel = null
	if _room_grid and is_instance_valid(_room_grid):
		_room_grid.queue_free()
	_room_grid = null
	_vault_rd             = null
	_pending_challenge_rd = null
	_passage_target_id    = ""
	_npc_panel_rd         = null
	_active_deals.clear()
	_deal_room_id         = ""
