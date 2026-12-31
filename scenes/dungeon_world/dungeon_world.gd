extends Node3D
## Root scene for the 3D isometric dungeon world.
## Loads DungeonData, spawns RoomInstance nodes on a grid, reveals rooms as the player enters.
## The departure table gives it its place on the stack, with {dungeon_id, quest_id}; a mission
## opens it with {dungeon_id, quest_id: "", mission_id} (MissionLauncher); the
## hub reopens a saved run with {resume_run} (snapshot_run / _resume_run).
## For F6 testing: set debug_dungeon_id in the editor and run the scene directly.

const _RoomInstance        = preload("res://scenes/dungeon_world/room_instance.tscn")
const _DungeonDoor         = preload("res://scenes/dungeon_world/dungeon_door.gd")
const _DungeonGround       = preload("res://scenes/dungeon_world/dungeon_ground.gd")
const _DungeonCombatBridge = preload("res://scenes/dungeon_world/dungeon_combat_bridge.gd")
const _QuestTracker        = preload("res://scenes/dungeon_world/dungeon_quest_tracker.gd")
const _GameMenuScene       = preload("res://scenes/menus/game_menu.tscn")
const _FollowCamera        = preload("res://scenes/dungeon_world/follow_camera.gd")
const _BodyRimLight        = preload("res://scenes/dungeon_world/body_rim_light.gd")
const _LootGen             = preload("res://scripts/systems/loot/loot_generator.gd")
const _RoomPanel           = preload("res://scenes/dungeon_world/dungeon_room_panel.gd")
const _CACHE_LOOT_TABLE    = preload("res://data/loot_tables/loot_dungeon_cache.tres")
const _VAULT_LOOT_TABLE    = preload("res://data/loot_tables/loot_dungeon_vault.tres")

const ROOM_SIZE       := preload("res://scenes/dungeon_world/room_instance.gd").ROOM_SIZE
const INTERACT_RADIUS := 5.0
## Reach of a shut door. With INTERACT_RADIUS it stays under half a room, so a door and
## the prop in the middle never answer together.
const DOOR_REACH      := 2.8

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

## Per-DungeonType visual theme: wall albedo, ambient light, background tint.
## Because combat happens inside the room itself, this IS the contextual
## combat environment — a cave fight looks like a cave, a garden like ruins.
const DUNGEON_THEMES: Dictionary = {
	Enums.DungeonType.HOUSE: {
		"wall": Color(0.38, 0.28, 0.20), "ambient": Color(0.45, 0.38, 0.30),
		"ambient_energy": 0.95, "bg": Color(0.05, 0.04, 0.03)},
	Enums.DungeonType.CAVE: {
		"wall": Color(0.30, 0.28, 0.27), "ambient": Color(0.30, 0.32, 0.40),
		"ambient_energy": 0.85, "bg": Color(0.02, 0.02, 0.04)},
	Enums.DungeonType.FOREST: {
		"wall": Color(0.26, 0.33, 0.20), "ambient": Color(0.32, 0.42, 0.30),
		"ambient_energy": 1.2, "bg": Color(0.03, 0.05, 0.03)},
	Enums.DungeonType.RUINS: {
		"wall": Color(0.42, 0.40, 0.35), "ambient": Color(0.45, 0.42, 0.38),
		"ambient_energy": 1.25, "bg": Color(0.05, 0.05, 0.06)},
	Enums.DungeonType.MINE: {
		"wall": Color(0.33, 0.26, 0.18), "ambient": Color(0.40, 0.32, 0.22),
		"ambient_energy": 0.85, "bg": Color(0.03, 0.02, 0.02)},
	Enums.DungeonType.SEWER: {
		"wall": Color(0.24, 0.28, 0.24), "ambient": Color(0.28, 0.35, 0.30),
		"ambient_energy": 0.75, "bg": Color(0.02, 0.03, 0.03)},
}

@export var debug_dungeon_id: String = "test_all_rooms"

static var _wall_shader_param_registered: bool = false

@onready var _camera:        Camera3D        = $Camera3D
@onready var _player:        CharacterBody3D = $DungeonPlayer
@onready var _minimap:       Control         = $DungeonMinimapLayer/DungeonMinimap
@onready var _minimap_layer: CanvasLayer     = $DungeonMinimapLayer

var _dungeon_data:       DungeonData = null
var _dungeon_id:         String      = ""
var _ground:            _DungeonGround = _DungeonGround.new()
## The ground of this room takes the place of the stash (dungeon_ground.gd).
var _current_room_id:   String      = "":
	set(value):
		_current_room_id = value
		if not value.is_empty():
			_ground.enter(value, GameManager.party)
			var room: RoomData = _find_room(value)
			if room:
				AudioManager.set_surroundings(RoomDressing.theme_of(room))
var _current_cell:      Vector2i    = Vector2i(-1, -1)  # local cell within the current room
var _prev_room_id:      String      = ""
var _room_nodes:        Dictionary  = {}
var _room_grid:         Node3D      = null
## Rooms and doors drawn before the fight, hidden during it (_begin_combat_view).
var _shown_before_combat: Array[Node3D] = []
var _fight_room_id: String = ""
## key (dungeon_door.gd key_of) -> door node, one per pair of connected rooms.
var _doors:             Dictionary  = {}
## room_id -> Array of {door, side}: the doors around each room.
var _room_doors:        Dictionary  = {}
## Shut door the prompt speaks of, null when it speaks of the room's prop.
var _door_in_reach:     _DungeonDoor = null
var _sack_in_reach:     bool        = false
## The party was told that every room is explored (once per run).
var _exit_offered:      bool        = false
var _cleared_rooms:     Dictionary  = {}  # room_id → true (combat cleared or one-time room used)
var _room_loot:         Dictionary  = {}  # room_id → Array[ItemData] in its shut chests (generated once, emptied on opening)
var _combat_bridge:      Node        = null
var _room_panel:         Node        = null  # active dungeon_room_panel instance
var _in_loot_transition: bool        = false
var _world_hud:          WorldHud    = null
var _prompt_visible:     bool        = false
var _quest_id:           String      = ""
## Set when the run is a mission dungeon: leaving after the boss pays the
## mission's rewards (MissionLauncher.finish_mission).
var _mission_id:         String      = ""
## The game as it was before the party came in, given back after a defeat
## (SaveManager.snapshot_game). Saved with the run.
var _game_before:        Dictionary  = {}
var _quest_tracker:      Control     = null
var _game_menu:          CanvasLayer = null
## Third-person camera placement (follow_camera.gd).
var _follow_cam = _FollowCamera.new()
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
## is_secret rooms with a non-null unlock_condition — re-checked on story flag changes.
var _secret_rooms:  Dictionary = {}  # room_id -> RoomData
var _secret_locked:  Dictionary = {}  # room_id -> bool (current lock state)
## Fires EventBus.dungeon_completed once per run when every combat threat
## (rooms + embedded cells) is cleared — drives KILL_ALL quest objectives.
var _dungeon_cleared_fired: bool = false


func _ready() -> void:
	_setup_camera()
	_setup_environment()
	add_child(_ground)
	EventBus.stash_changed.connect(_refresh_sack)
	_world_hud = WorldHud.new()
	add_child(_world_hud)
	_setup_quest_tracker()
	_setup_game_menu()
	EventBus.story_flag_set.connect(_on_secret_room_flag_changed)
	# A save made while this scene exists stores the run (snapshot_run).
	DungeonManager.set_run_owner(self)
	AudioManager.enter_place("dungeon")
	if not debug_dungeon_id.is_empty():
		if not GameManager.party:
			GameManager.new_game()
		_player.refresh_visuals()
		_load_dungeon(debug_dungeon_id)


## Tracker lives inside the minimap CanvasLayer so combat hides both together.
func _setup_quest_tracker() -> void:
	_quest_tracker = _QuestTracker.new()
	_minimap_layer.add_child(_quest_tracker)


## game_menu.tscn is a persistent overlay (instantiate once, toggle visibility
## via .toggle() — see its own doc comment), NOT a scene to push/pop. It starts
## hidden and manages its own pause/unpause; ESC below only calls .toggle().
func _setup_game_menu() -> void:
	_game_menu = _GameMenuScene.instantiate()
	add_child(_game_menu)
	_game_menu.can_open = _is_walking
	_game_menu.closed.connect(_refresh_prompt)


## Items were put down or taken in the party's room, on whatever screen.
func _refresh_sack() -> void:
	if not _current_room_id.is_empty():
		_ground.refresh(_player.position, _room_world_pos(_current_room_id))


## False during a fight, in a room's panel and while another screen opens: the
## menu stays shut and the cursor free.
func _is_walking() -> bool:
	return not (_combat_bridge or _room_panel or _in_loot_transition \
		or SceneManager.is_transitioning())


func receive_data(data: Dictionary) -> void:
	if data.has("resume_run"):
		_resume_run(data["resume_run"])
		return
	var dungeon_id: String = str(data.get("dungeon_id", ""))
	if dungeon_id.is_empty():
		# Returning from a pushed scene (loot, shop, blacksmith, dialogue…).
		if _in_loot_transition:
			_in_loot_transition = false
			_sync_follow_camera()
		# Re-enable player input regardless of what we returned from.
		if _player:
			_player.set_process_input(true)
			_player.set_physics_process(true)
		AudioManager.enter_place("dungeon")
		if _quest_tracker:
			_quest_tracker.refresh()
		return
	_quest_id = str(data.get("quest_id", ""))
	_mission_id = str(data.get("mission_id", ""))
	_clear_rooms()
	_game_before = SaveManager.snapshot_game()
	_load_dungeon(dungeon_id)
	if _quest_tracker:
		_quest_tracker.setup(_quest_id)


## Held while walking, free for a fight, a room's panel and the next screen.
func get_wanted_cursor() -> Input.MouseMode:
	return Input.MOUSE_MODE_CAPTURED if _is_walking() else Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	# Checked here rather than by every caller. The game menu pauses the tree
	# and frees the cursor itself.
	if Input.mouse_mode != get_wanted_cursor():
		Input.mouse_mode = get_wanted_cursor()
	if not _combat_bridge and not _in_loot_transition and not _room_panel:
		# Snapped to the pivot: the leader stays at the same place on screen.
		_sync_follow_camera()
	_check_room_entry()
	var room_node: Node3D = _room_nodes.get(_current_room_id)
	if room_node:
		_player.floor_kind = room_node.floor_kind_at(_player.global_position)
	_check_exit_offer()
	_check_interact_prompt()
	# No material reads this since the kit walls (PR 7); it stays for the
	# planned Phase 3 wall fade (dungeon_wall.gdshader).
	RenderingServer.global_shader_parameter_set("dungeon_player_pos", _player.global_position)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_walking():
		return
	# ESC opens the persistent game menu overlay (party, inventory, save...).
	# The menu pauses the tree itself and closes on its own Escape handler —
	# this only fires to OPEN it, since dungeon_world stops receiving
	# unhandled_input while the tree is paused.
	if event.is_action_pressed("escape"):
		# Give the cursor back so the menu is usable. _process recaptures it
		# once play resumes.
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if _game_menu:
			_game_menu.toggle()
		return
	if event.is_action_pressed("interact") and _prompt_visible:
		_try_interact()


# =============================================================
# Setup
# =============================================================

func _check_interact_prompt() -> void:
	if _combat_bridge or _room_panel or _in_loot_transition:
		_set_prompt_visible(false)
		return
	var door: _DungeonDoor = _find_door_in_reach()
	if door:
		_set_prompt_visible(true, door)
		return
	if _ground.is_in_reach(_player.position):
		_set_prompt_visible(true, null, true)
		return
	var room_node = _room_nodes.get(_current_room_id)
	if not room_node or not room_node.has_interactable():
		_set_prompt_visible(false)
		return
	var dist: float = _player.global_position.distance_to(
		room_node.interactable_world_position())
	_set_prompt_visible(dist <= INTERACT_RADIUS)


## `door`: the shut door the prompt speaks of; `sack`: it is about what lies in the room.
## Neither: the room's prop.
func _set_prompt_visible(show: bool, door: _DungeonDoor = null, sack: bool = false) -> void:
	if _prompt_visible == show and _door_in_reach == door and _sack_in_reach == sack:
		return
	_prompt_visible = show
	_door_in_reach = door
	_sack_in_reach = sack
	_refresh_prompt()


## The key may have been changed in the menu.
func _refresh_prompt() -> void:
	if _prompt_visible and _door_in_reach:
		_world_hud.show_prompt("Sealed door" if _is_door_sealed(_door_in_reach) else "Open the door")
	elif _prompt_visible and _sack_in_reach:
		_world_hud.show_prompt("Open the sack")
	elif _prompt_visible:
		var room: RoomData = _find_room(_current_room_id)
		_world_hud.show_prompt(room.display_name if room and not room.display_name.is_empty() else "Interact")
	else:
		_world_hud.hide_prompt()


func _try_interact() -> void:
	if _door_in_reach:
		_try_open_door(_door_in_reach)
		return
	if _sack_in_reach:
		_open_sack()
		return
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


## What the party left in this room.
func _open_sack() -> void:
	_in_loot_transition = true
	SceneManager.push_scene("res://scenes/loot/loot.tscn", {"source": "dungeon", "title": "Left here"})


func _setup_camera() -> void:
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.fov = 75.0
	_camera.near = 0.05
	_camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_sync_follow_camera()


func _sync_follow_camera() -> void:
	## Put the camera behind the party leader (third person, follow_camera.gd).
	if not _player:
		return
	_follow_cam.sync(_camera, _player)


## Moves the leader to pos and lines the followers up behind it, so the
## party does not stand stacked on one spot after a spawn or a jump.
func _place_party(pos: Vector3) -> void:
	# Set the height first: teleport_party keeps the current Y.
	_player.position = pos
	_player.teleport_party(pos, -_player.global_transform.basis.z)


var _environment: Environment = null

func _setup_environment() -> void:
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_COLOR
	_environment.background_color = Color(0.04, 0.03, 0.08)
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color(0.35, 0.30, 0.40)
	_environment.ambient_light_energy = 1.05
	# corners and joints darken; almost only the ambient light, not what a torch lights
	_environment.ssao_enabled = true
	_environment.ssao_radius = 1.2
	_environment.ssao_intensity = 2.4
	_environment.ssao_light_affect = 0.15
	# a halo around what shines by itself: flames, crystals, runes
	_environment.glow_enabled = true
	_environment.glow_intensity = 0.7
	_environment.glow_bloom = 0.0
	_environment.glow_hdr_threshold = 1.1
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = _environment
	add_child(we)
	add_child(_BodyRimLight.new())


## Applies the DungeonType theme to ambience. The theme's wall colour is still
## passed to rooms but unused since the walls are VoxelGen kit pieces.
func _apply_dungeon_theme(dtype: Enums.DungeonType) -> void:
	var theme_cfg: Dictionary = DUNGEON_THEMES.get(dtype, {})
	if theme_cfg.is_empty() or not _environment:
		return
	_environment.background_color    = theme_cfg["bg"]
	_environment.ambient_light_color = theme_cfg["ambient"]
	_environment.ambient_light_energy = float(theme_cfg["ambient_energy"])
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
	_dungeon_id = dungeon_id
	_apply_dungeon_theme(_dungeon_data.dungeon_type)
	_spawn_rooms(_dungeon_data)
	var entry_pos: Vector3 = _room_world_pos(_dungeon_data.entry_room_id)
	_current_room_id = _dungeon_data.entry_room_id
	_reveal_room(_dungeon_data.entry_room_id)
	_place_party(entry_pos + Vector3(0.0, 1.0, 0.0))
	_sync_follow_camera()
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
		var theme_cfg: Dictionary = DUNGEON_THEMES.get(dungeon_data.dungeon_type, {})
		inst.setup(room_data, _door_specs_for(room_data), theme_cfg.get("wall", Color(0.32, 0.27, 0.23)))
		_room_nodes[room_data.id] = inst
		if room_data.is_secret and room_data.unlock_condition:
			_secret_rooms[room_data.id] = room_data
	_spawn_doors(dungeon_data)
	_refresh_secret_room_locks()


## Resolves each connection to {side, offset}: which footprint cell along that
## side carries the door, derived from the neighbour's grid position.
func _door_specs_for(rd: RoomData) -> Array:
	var specs: Array = []
	var fp: Vector2i = Vector2i(maxi(1, rd.footprint.x), maxi(1, rd.footprint.y))
	var sides: Array = rd.connections.keys()
	for i in range(sides.size()):
		var side: String = str(sides[i])
		var nbr: RoomData = _find_room(str(rd.connections[side]))
		var offset: int = 0
		if nbr:
			if side == "N" or side == "S":
				offset = clampi(nbr.grid_position.x - rd.grid_position.x, 0, fp.x - 1)
			else:
				offset = clampi(nbr.grid_position.y - rd.grid_position.y, 0, fp.y - 1)
		specs.append({"side": side, "offset": offset})
	return specs


func _reveal_room(room_id: String) -> void:
	if _room_nodes.has(room_id):
		_room_nodes[room_id].reveal()
		_show_doors_of(room_id)


## World-space centre of a room (footprint-aware for multi-cell rooms).
func _room_world_pos(room_id: String) -> Vector3:
	if not _dungeon_data:
		return Vector3.ZERO
	for i in range(_dungeon_data.rooms.size()):
		var rd: RoomData = _dungeon_data.rooms[i]
		if rd.id == room_id:
			var fp: Vector2i = Vector2i(maxi(1, rd.footprint.x), maxi(1, rd.footprint.y))
			return Vector3(
				(rd.grid_position.x + (fp.x - 1) * 0.5) * ROOM_SIZE,
				0.0,
				(rd.grid_position.y + (fp.y - 1) * 0.5) * ROOM_SIZE)
	return Vector3.ZERO


func _find_room(room_id: String) -> RoomData:
	if not _dungeon_data:
		return null
	for i in range(_dungeon_data.rooms.size()):
		if _dungeon_data.rooms[i].id == room_id:
			return _dungeon_data.rooms[i]
	return null


# =============================================================
# Doors (dungeon_door.gd): shut until the party opens them
# =============================================================

func _spawn_doors(dungeon_data: DungeonData) -> void:
	for i in range(dungeon_data.rooms.size()):
		var rd: RoomData = dungeon_data.rooms[i]
		var room_node: Node3D = _room_nodes[rd.id]
		var specs: Array = room_node.get_door_specs()
		for s in range(specs.size()):
			var side: String = str(specs[s]["side"])
			var other: String = str(rd.connections[side])
			if not _room_nodes.has(other):
				continue
			var key: String = _DungeonDoor.key_of(rd.id, other)
			if not _doors.has(key):
				var door: _DungeonDoor = _DungeonDoor.new()
				_room_grid.add_child(door)
				door.setup(rd.id, other)
				var gap: Vector3 = room_node.door_gap_geometry(side, int(specs[s]["offset"]))["pos"]
				door.position = room_node.position + Vector3(gap.x, 0.0, gap.z)
				door.rotation.y = 0.0 if side == "N" or side == "S" else PI / 2.0
				door.visible = false
				_doors[key] = door
			if not _room_doors.has(rd.id):
				_room_doors[rd.id] = []
			(_room_doors[rd.id] as Array).append({"door": _doors[key], "side": side})


## A door shows as soon as one of its rooms does.
func _show_doors_of(room_id: String) -> void:
	var doors: Array = _room_doors.get(room_id, [])
	for i in range(doors.size()):
		(doors[i]["door"] as Node3D).visible = true


func _find_door_in_reach() -> _DungeonDoor:
	var doors: Array = _room_doors.get(_current_room_id, [])
	for i in range(doors.size()):
		var door: _DungeonDoor = doors[i]["door"]
		var away: Vector3 = door.global_position - _player.global_position
		if not door.is_open() and Vector2(away.x, away.z).length() <= DOOR_REACH:
			return door
	return null


## True while either side is a secret room whose condition is not met.
func _is_door_sealed(door: _DungeonDoor) -> bool:
	for id in door.room_ids:
		if _secret_locked.get(id, false):
			return true
	return false


## Opens a door, for good, and shows the room behind it.
func _try_open_door(door: _DungeonDoor) -> void:
	if _is_door_sealed(door):
		_world_hud.say("Something holds this door shut.")
		AudioManager.play_sfx("error_invalid")
		return
	door.open_from(_player.global_position)
	AudioManager.play_sfx("chest_open")
	_reveal_room(door.get_other_room(_current_room_id))


# =============================================================
# Secret rooms (is_secret + unlock_condition)
# =============================================================

## Pure boolean gate — unit-testable without a live GameManager/DungeonManager.
static func is_room_locked(is_secret: bool, has_unlock_condition: bool, condition_met: bool) -> bool:
	return is_secret and has_unlock_condition and not condition_met


## Locks/unlocks every doorway on each registered secret room based on its
## unlock_condition. Called once after rooms are built and again whenever a
## story flag changes. Newly-unlocked rooms get a toast; they are revealed when
## the party opens their door.
func _refresh_secret_room_locks() -> void:
	var ids: Array = _secret_rooms.keys()
	for i in range(ids.size()):
		var room_id: String = str(ids[i])
		var rd: RoomData = _secret_rooms[room_id]
		var room_node = _room_nodes.get(room_id)
		if not room_node:
			continue
		var condition_met: bool = DungeonManager.check_condition(rd.unlock_condition as UnlockCondition)
		var locked: bool = is_room_locked(rd.is_secret, rd.unlock_condition != null, condition_met)
		var was_locked: bool = _secret_locked.get(room_id, true)
		var specs: Array = room_node.get_door_specs()
		if locked:
			for s in range(specs.size()):
				var spec: Dictionary = specs[s]
				room_node.lock_door(str(spec.get("side", "")), int(spec.get("offset", 0)))
		else:
			for s in range(specs.size()):
				var spec: Dictionary = specs[s]
				room_node.unlock_door(str(spec.get("side", "")), int(spec.get("offset", 0)))
			if was_locked:
				_world_hud.say("A new path has been revealed.")
		_secret_locked[room_id] = locked
	_refresh_prompt()  # the party may stand at one of these doors


func _on_secret_room_flag_changed(_flag_key: String, _flag_value: String) -> void:
	_refresh_secret_room_locks()


# =============================================================
# Room entry detection
# =============================================================

## Local footprint cell at world position (px, pz), or (-1,-1) when outside.
static func room_cell_at(grid_pos: Vector2i, footprint: Vector2i, px: float, pz: float) -> Vector2i:
	var fp: Vector2i = Vector2i(maxi(1, footprint.x), maxi(1, footprint.y))
	var half: float = ROOM_SIZE * 0.5
	var dx: float = px - (grid_pos.x * ROOM_SIZE - half)
	var dz: float = pz - (grid_pos.y * ROOM_SIZE - half)
	if dx < 0.0 or dz < 0.0 or dx >= fp.x * ROOM_SIZE or dz >= fp.y * ROOM_SIZE:
		return Vector2i(-1, -1)
	return Vector2i(int(dx / ROOM_SIZE), int(dz / ROOM_SIZE))


func _check_room_entry() -> void:
	if not _dungeon_data or _combat_bridge or _room_panel:
		return
	var px: float = _player.position.x
	var pz: float = _player.position.z
	for i in range(_dungeon_data.rooms.size()):
		var rd: RoomData = _dungeon_data.rooms[i]
		var cell: Vector2i = room_cell_at(rd.grid_position, rd.footprint, px, pz)
		if cell.x < 0:
			continue
		if rd.id != _current_room_id:
			_prev_room_id    = _current_room_id
			_current_room_id = rd.id
			_current_cell    = cell
			_reveal_room(rd.id)
			_minimap.reveal_room(rd.id)
			_minimap.set_current_room(rd.id)
			_on_room_entered(rd)
			_check_combat_cell(rd, cell)
		elif cell != _current_cell:
			# Moved between cells inside a multi-cell room.
			_current_cell = cell
			_check_combat_cell(rd, cell)
		return


func _on_room_entered(rd: RoomData) -> void:
	# Record the visit in DungeonManager (visit_count conditions, quest signals).
	DungeonManager.mark_room_visited(_dungeon_id, rd.id)
	# COMBAT/BOSS auto-trigger on entry; EXIT prompts on entry (it has no prop);
	# EVENT rooms fire their weighted event pool on entry (traps must not be
	# opt-in). All other interactable rooms wait for the player to press E.
	if rd.room_type == Enums.RoomType.COMBAT or rd.room_type == Enums.RoomType.BOSS:
		if not _cleared_rooms.has(rd.id) and not rd.encounter_id.is_empty():
			_start_dungeon_combat(rd)
	elif rd.room_type == Enums.RoomType.EXIT:
		_open_exit_panel()
	elif rd.room_type == Enums.RoomType.EVENT:
		_fire_room_events(rd)


# =============================================================
# Combat
# =============================================================

## Starts combat in a room. encounter_override (from an event or combat cell)
## takes priority over the room's encounter_id. clear_key defaults to the room
## id; embedded cells pass their own key so per-cell state stays separate.
## arena_cell centres the battle on that footprint cell instead of the origin.
func _start_dungeon_combat(rd: RoomData, encounter_override: String = "",
		clear_key: String = "", arena_cell: Vector2i = Vector2i(-1, -1)) -> void:
	var room_node: Node3D = _room_nodes.get(rd.id) as Node3D
	if not room_node:
		push_error("[DungeonWorld] Room node not found for combat: %s" % rd.id)
		return
	var encounter_id: String = encounter_override if not encounter_override.is_empty() else rd.encounter_id
	_combat_bridge = _DungeonCombatBridge.new()
	add_child(_combat_bridge)
	_combat_bridge.room_node        = room_node
	_combat_bridge.dungeon_camera   = _camera
	_combat_bridge.dungeon_player   = _player
	_combat_bridge.minimap_layer    = _minimap_layer
	_combat_bridge.entry_rotation_y = _get_entry_rotation_y(_prev_room_id, rd.id)
	_combat_bridge.dungeon_modifiers = _dungeon_modifiers
	if arena_cell.x >= 0:
		_combat_bridge.arena_offset = Vector3(
			arena_cell.x * ROOM_SIZE, 0.0, arena_cell.y * ROOM_SIZE)
	var key: String = clear_key if not clear_key.is_empty() else rd.id
	_combat_bridge.combat_ended.connect(_on_combat_ended.bind(key))
	_combat_bridge.view_moved.connect(_update_combat_cutaway)
	_begin_combat_view(rd.id)
	_combat_bridge.start(encounter_id)


## The fight's camera orbits outside the room: only the room it is in stays drawn, its
## doors shut, and _update_combat_cutaway opens the side the camera looks from.
func _begin_combat_view(room_id: String) -> void:
	_fight_room_id = room_id
	_ground.visible = false
	_shown_before_combat.clear()
	var nodes: Array = _room_nodes.values() + _doors.values()
	for i in range(nodes.size()):
		var node: Node3D = nodes[i]
		if node.visible:
			_shown_before_combat.append(node)
			node.visible = node == _room_nodes[room_id]
	var doors: Array = _room_doors.get(room_id, [])
	for i in range(doors.size()):
		var door: _DungeonDoor = doors[i]["door"]
		door.show_shut(true)
	_update_combat_cutaway(_camera.global_position)


## `seen_from`: where the fight is drawn from.
func _update_combat_cutaway(seen_from: Vector3) -> void:
	if not _room_nodes.has(_fight_room_id):
		return
	var room_node: Node3D = _room_nodes[_fight_room_id]
	room_node.update_cutaway(seen_from)
	var doors: Array = _room_doors.get(_fight_room_id, [])
	for i in range(doors.size()):
		(doors[i]["door"] as Node3D).visible = room_node.is_side_shown(doors[i]["side"])


func _end_combat_view() -> void:
	for i in range(_shown_before_combat.size()):
		_shown_before_combat[i].visible = true
	_shown_before_combat.clear()
	_ground.visible = true
	if _room_nodes.has(_fight_room_id):
		_room_nodes[_fight_room_id].end_cutaway()
	var doors: Array = _room_doors.get(_fight_room_id, [])
	for i in range(doors.size()):
		var door: _DungeonDoor = doors[i]["door"]
		door.show_shut(false)


## Fires the embedded combat cell the player just stepped onto (if uncleared).
func _check_combat_cell(rd: RoomData, cell: Vector2i) -> void:
	if _combat_bridge or rd.combat_cells.is_empty():
		return
	for i in range(rd.combat_cells.size()):
		var cc: DungeonCombatCellData = rd.combat_cells[i]
		if cc.cell != cell or cc.encounter_id.is_empty():
			continue
		var key: String = combat_cell_key(rd.id, cell)
		if not _cleared_rooms.has(key):
			_start_dungeon_combat(rd, cc.encounter_id, key, cell)
		return


static func combat_cell_key(room_id: String, cell: Vector2i) -> String:
	return "%s#%d_%d" % [room_id, cell.x, cell.y]


## Drops the danger marker of the embedded combat cell named by `key`
## (combat_cell_key format). No-op for a plain room id.
func _clear_cell_marker_for_key(key: String) -> void:
	if not key.contains("#"):
		return
	var parts: PackedStringArray = key.get_slice("#", 1).split("_")
	var room_node: Node = _room_nodes.get(key.get_slice("#", 0))
	if room_node and parts.size() == 2:
		room_node.clear_cell_marker(Vector2i(int(parts[0]), int(parts[1])))


func _all_combat_cells_cleared(rd: RoomData) -> bool:
	for i in range(rd.combat_cells.size()):
		var cc: DungeonCombatCellData = rd.combat_cells[i]
		if cc.encounter_id.is_empty():
			continue
		if not _cleared_rooms.has(combat_cell_key(rd.id, cc.cell)):
			return false
	return true


func _on_combat_ended(result: Dictionary, room_id: String) -> void:
	var victory: bool = result.get("victory", false)
	DebugLogger.log_info("Combat ended — room: %s, victory: %s" % [room_id, victory], "DungeonWorld")
	if not result.get("player_fled", false) and (not victory or GameManager.party.is_squad_down()):
		_go_back_before_the_dungeon()
		return
	if victory:
		_cleared_rooms[room_id] = true
		var base_id: String = room_id.get_slice("#", 0)
		if base_id == room_id:
			_minimap.set_room_used(room_id)
		else:
			# Embedded combat cell: drop its danger marker; grey the room on
			# the minimap only once every cell in it is cleared.
			_clear_cell_marker_for_key(room_id)
			var cell_rd: RoomData = _find_room(base_id)
			if cell_rd and _all_combat_cells_cleared(cell_rd):
				_minimap.set_room_used(base_id)
		if not _dungeon_cleared_fired and is_dungeon_fully_cleared(_dungeon_data.rooms, _cleared_rooms):
			_dungeon_cleared_fired = true
			EventBus.dungeon_completed.emit(_dungeon_id)
	if _combat_bridge and is_instance_valid(_combat_bridge):
		_combat_bridge.queue_free()
	_combat_bridge = null

	if not victory:
		_end_combat_view()
		_sync_follow_camera()
		AudioManager.enter_place("dungeon")  # fled, the party walks again
		return

	_wait_for_loot_screen(result)
	_in_loot_transition = true
	var enc_data: EncounterData = result.get("encounter_data") as EncounterData
	var loot: Array = _LootGen.generate_loot(enc_data, result.get("enemy_entities", []))
	var loot_data: Dictionary = {
		"loot":               loot,
		"gold":               result.get("gold_earned", 0),
		"source":             "dungeon",
		"title":              "Victory!",
	}
	SceneManager.push_scene("res://scenes/loot/loot.tscn", loot_data)


## The party has fallen: it is in the village again, as it was before it left. What it
## found, spent and did since is undone (docs/decisions/2026-12-26-defeat-undoes-the-dungeon.md).
func _go_back_before_the_dungeon() -> void:
	# Nothing may start in the rooms while the screen fades.
	set_process(false)
	_player.set_process_input(false)
	_player.set_physics_process(false)
	_ground.close()
	if not _game_before.is_empty():
		SaveManager.restore_game(_game_before)
	DungeonManager.set_run_owner(null)
	SceneManager.pop_scene({"party_fell": true})


## Restores the camera and the hidden walls once the loot screen signals it is fully
## visible, so the player never sees the snap.
func _wait_for_loot_screen(result: Dictionary) -> void:
	var nav_size: float   = float(result.get("_nav_cam_size",     24.0))
	var nav_rot:  Vector3 = result.get("_nav_cam_rotation", _camera.rotation_degrees)
	EventBus.loot_screen_shown.connect(
		func() -> void:
			_camera.size             = nav_size
			_camera.rotation_degrees = nav_rot
			_end_combat_view(),
		CONNECT_ONE_SHOT
	)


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
		"choice_selected": _do_choice_selected(payload as int)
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
		"title":              "Vault",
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
	var display_deals: Array = []
	for i in range(_active_deals.size()):
		var deal: DungeonDealData = _active_deals[i]
		display_deals.append({
			"item_name":       _deal_item_display_name(deal.offered_item_id),
			"cost_label":      _deal_cost_label(deal),
			"index":           i,
			"affordable":      is_deal_payable(deal, gold, _list_carried()),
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
			var payment: Dictionary = _find_payment(deal.required_item_type)
			if payment.is_empty():
				return "1 %s" % Enums.get_item_type_short_name(deal.required_item_type)
			return "%s, from %s" % [payment["placed"].item_data.display_name,
				GameManager.party.roster[payment["hero_id"]].display_name]
		Enums.DealCostType.STAT:
			return "-%d %s" % [deal.stat_reduction, Enums.get_stat_name(deal.stat_to_reduce)]
	return "?"


## True if the given gold and carried items can pay the deal's cost. Static for unit testing.
## STAT costs are always payable — the price is a permanent stat reduction.
static func is_deal_payable(deal: DungeonDealData, gold: int, carried: Array) -> bool:
	match deal.cost_type:
		Enums.DealCostType.GOLD:
			return gold >= deal.gold_cost
		Enums.DealCostType.ITEM_TYPE:
			for i in range(carried.size()):
				var item = carried[i]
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
	if not is_deal_payable(deal, GameManager.gold, _list_carried()):
		_show_info_panel("The figure shakes its head", "\"You cannot pay this price.\"")
		return
	match deal.cost_type:
		Enums.DealCostType.GOLD:
			GameManager.add_gold(-deal.gold_cost)
		Enums.DealCostType.ITEM_TYPE:
			_take_payment(deal.required_item_type)
		Enums.DealCostType.STAT:
			_apply_stat_reduction(deal.stat_to_reduce, deal.stat_reduction, char_idx)
	var place: String = _give_deal_item(deal.offered_item_id)
	_show_info_panel("The bargain is struck",
		"%s is yours: it is %s.\nThe contract burns away." % [_deal_item_display_name(deal.offered_item_id), place])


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


## Returns where the item went.
func _give_deal_item(item_id: String) -> String:
	if item_id.is_empty() or not GameManager.party:
		return ""
	var item: ItemData = ItemDatabase.get_item(item_id)
	if not item:
		push_error("[DungeonWorld] Deal item not found in ItemDatabase: %s" % item_id)
		return ""
	# Duplicate so mutations (rotation, merging) never touch the database instance.
	return GameManager.receive_item(item.duplicate() as ItemData)


## A deal is paid with what the squad carries, the cheapest item first.
func _find_payment(item_type: Enums.ItemType) -> Dictionary:
	return GameManager.party.find_carried(
		func(item: ItemData) -> bool: return item.item_type == item_type)


func _list_carried() -> Array:
	return GameManager.party.list_carried() if GameManager.party else []


func _take_payment(item_type: Enums.ItemType) -> void:
	var payment: Dictionary = _find_payment(item_type)
	GameManager.party.grid_inventories[payment["hero_id"]].remove_item(payment["placed"])
	EventBus.inventory_changed.emit(payment["hero_id"])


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


## True when `rooms` holds at least one BOSS room. Static for unit testing.
static func has_boss_room(rooms: Array) -> bool:
	for i in range(rooms.size()):
		var rd: RoomData = rooms[i]
		if rd.room_type == Enums.RoomType.BOSS:
			return true
	return false


## True when every COMBAT/BOSS room and every embedded combat cell (in ANY
## room) is in `cleared` — drives KILL_ALL quest objectives via
## EventBus.dungeon_completed. A dungeon with no combat content is trivially
## "fully cleared". Static for unit testing.
static func is_dungeon_fully_cleared(rooms: Array, cleared: Dictionary) -> bool:
	for i in range(rooms.size()):
		var rd: RoomData = rooms[i]
		if (rd.room_type == Enums.RoomType.COMBAT or rd.room_type == Enums.RoomType.BOSS) \
				and not cleared.has(rd.id):
			return false
		for c in range(rd.combat_cells.size()):
			var cc: DungeonCombatCellData = rd.combat_cells[c]
			if not cc.encounter_id.is_empty() and not cleared.has(combat_cell_key(rd.id, cc.cell)):
				return false
	return true


## True when every room that is not secret has been entered. Static for unit testing.
static func is_fully_explored(rooms: Array, entered_ids: Array) -> bool:
	for i in range(rooms.size()):
		var rd: RoomData = rooms[i]
		if not rd.is_secret and not entered_ids.has(rd.id):
			return false
	return true


## Every fight won and every room that is not secret entered.
func _is_dungeon_finished() -> bool:
	return _dungeon_data != null and is_dungeon_fully_cleared(_dungeon_data.rooms, _cleared_rooms) \
		and is_fully_explored(_dungeon_data.rooms, _minimap.get_revealed_ids())


## Offers the way out, once, when nothing is left to explore nor to fight. It
## waits until the party walks freely and is done with the last room: its prop is used, or
## they have left it.
func _check_exit_offer() -> void:
	if _exit_offered or not _dungeon_data or not _is_walking():
		return
	if not _is_dungeon_finished():
		return
	var room_node: Node3D = _room_nodes.get(_current_room_id)
	if room_node and room_node.has_interactable() and not _minimap.is_room_used(_current_room_id):
		return
	_exit_offered = true
	var panel: Node = _RoomPanel.new()
	add_child(panel)
	panel.show_explored(_ground.count_left())
	_open_panel(panel)


func _open_exit_panel() -> void:
	var rooms: Array = _dungeon_data.rooms if _dungeon_data else []
	var can_leave: bool = is_boss_defeated(rooms, _cleared_rooms)
	if _is_dungeon_finished():
		_exit_offered = true  # this panel already asks
	DebugLogger.log_info("Exit check — cleared rooms: %s, can leave: %s"
		% [str(_cleared_rooms.keys()), can_leave], "DungeonWorld")
	var panel: Node = _RoomPanel.new()
	add_child(panel)
	panel.show_exit(can_leave, _ground.count_left())
	_open_panel(panel)


## Back to the village, which tells what a mission paid.
func _do_exit_leave() -> void:
	var news: Dictionary = {}
	_ground.close()  # first: what the mission gives goes in the stash
	if not _mission_id.is_empty():
		# A mission pays only for a beaten boss: no data or no BOSS room pays nothing.
		var rooms: Array = _dungeon_data.rooms if _dungeon_data else []
		var boss_beaten: bool = has_boss_room(rooms) and is_boss_defeated(rooms, _cleared_rooms)
		var outcome: Dictionary = MissionLauncher.finish_mission(_mission_id, boss_beaten)
		if outcome.complete:
			news = {"mission_done": _mission_id, "gold": outcome.gold_awarded,
				"items": outcome.items}
		_mission_id = ""
	SceneManager.pop_scene(news)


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
		"title":              "Cache",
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
	_place_party(target_pos + Vector3(0.0, 1.0, 0.0))
	_current_room_id = _passage_target_id
	_minimap.set_current_room(_passage_target_id)
	_sync_follow_camera()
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
			# GENERIC / QUEST_GIVER / PARTY_MANAGER / unknown: open the
			# flag-appropriate conversation (conditional ones take priority).
			var convo: DialogueConversation = _resolve_npc_conversation(npc_data)
			if convo:
				SceneManager.push_scene("res://scenes/dialogue/dialogue_ui.tscn",
					{"npc_id": npc_id, "dialogue_tree": convo})


## Conditional conversations take priority — first whose flag matches wins;
## falls back to the first unconditional conversation. (Ported from the old
## grid dungeon so quest NPCs react to story state inside dungeons.)
func _resolve_npc_conversation(npc: NpcData) -> DialogueConversation:
	for i in range(npc.conversations.size()):
		var c: DialogueConversation = npc.conversations[i]
		if c.condition_flag.is_empty():
			continue
		var actual: Variant = GameManager.get_flag(c.condition_flag, null)
		if str(actual) == str(c.condition_value):
			return c
	for i in range(npc.conversations.size()):
		var c: DialogueConversation = npc.conversations[i]
		if c.condition_flag.is_empty():
			return c
	return null


# =============================================================
# EVENT rooms — weighted one-shot event pools (ported from the
# old grid dungeon, panels adapted to DungeonRoomPanel)
# =============================================================

var _pending_choice_options: Array = []  # DungeonChoiceOption refs while a choice panel is open

## Picks one event from a pool: drops already-triggered one-shots and events
## with unmet conditions, then weighted-rolls the rest. Null when none eligible.
static func pick_event(events: Array, triggered_ids: Array) -> DungeonEventData:
	var eligible: Array = []
	for i in range(events.size()):
		var ev: DungeonEventData = events[i] as DungeonEventData
		if not ev:
			continue
		if ev.one_shot and not ev.id.is_empty() and ev.id in triggered_ids:
			continue
		if not DungeonManager.check_all_conditions(ev.conditions):
			continue
		eligible.append(ev)
	if eligible.is_empty():
		return null
	var total_weight: float = 0.0
	for i in range(eligible.size()):
		total_weight += (eligible[i] as DungeonEventData).weight
	var roll: float = randf() * total_weight
	var cumulative: float = 0.0
	for i in range(eligible.size()):
		var ev: DungeonEventData = eligible[i]
		cumulative += ev.weight
		if roll < cumulative:
			return ev
	return eligible[eligible.size() - 1]


func _fire_room_events(rd: RoomData) -> void:
	var rs: DungeonManager.RoomState = DungeonManager.get_room_state(_dungeon_id, rd.id)
	if rd.events.is_empty():
		# Flavour text on first visit only.
		if rs.visit_count > 1:
			return
		var desc: String = rd.first_visit_description \
			if not rd.first_visit_description.is_empty() else "Nothing of interest here."
		_show_info_panel(rd.display_name, desc)
		return
	var chosen: DungeonEventData = pick_event(rd.events, rs.triggered_event_ids)
	if not chosen:
		DebugLogger.log_info("No eligible events in room: %s" % rd.id, "DungeonWorld")
		return
	if chosen.one_shot and not chosen.id.is_empty():
		DungeonManager.trigger_event(_dungeon_id, rd.id, chosen.id)
	_dispatch_event(chosen, rd)


func _dispatch_event(ev: DungeonEventData, rd: RoomData) -> void:
	match ev.event_type:
		Enums.DungeonEventType.INSPECTION:
			var text: String = ev.inspection_text \
				if not ev.inspection_text.is_empty() else rd.first_visit_description
			_show_info_panel(rd.display_name, text)
		Enums.DungeonEventType.CLUE:
			if not ev.clue_id.is_empty():
				DungeonManager.collect_clue(ev.clue_id)
			var clue_text: String = "You found something useful." \
				if ev.inspection_text.is_empty() else ev.inspection_text
			_show_info_panel(rd.display_name, clue_text)
		Enums.DungeonEventType.TRAP:
			_apply_trap_damage(ev.trap_damage, rd.display_name)
		Enums.DungeonEventType.LOOT:
			_handle_event_loot(ev, rd.display_name)
		Enums.DungeonEventType.ADD_ITEM:
			_handle_event_add_item(ev, rd.display_name)
		Enums.DungeonEventType.UNLOCK_RECIPE:
			_handle_event_unlock_recipe(ev, rd.display_name)
		Enums.DungeonEventType.CHOICE:
			_handle_event_choice(ev, rd.display_name)
		Enums.DungeonEventType.BLESSING:
			_handle_event_blessing(ev, rd.display_name)
		Enums.DungeonEventType.HIDDEN_PASSAGE:
			_handle_event_hidden_passage(ev, rd.display_name)
		Enums.DungeonEventType.NPC_DIALOGUE:
			if not ev.dialogue_npc_id.is_empty():
				_do_npc_select(ev.dialogue_npc_id)
		Enums.DungeonEventType.ENCOUNTER, \
		Enums.DungeonEventType.AMBUSH, \
		Enums.DungeonEventType.UNIQUE_ENCOUNTER:
			if not ev.encounter_id.is_empty():
				_start_dungeon_combat(rd, ev.encounter_id)
		_:
			DebugLogger.log_warn("Event type %d not implemented" % ev.event_type, "DungeonWorld")


func _apply_trap_damage(damage: int, room_name: String) -> void:
	if damage <= 0 or not GameManager.party:
		return
	var tree: PassiveTreeData = PassiveTreeDatabase.get_passive_tree()
	var squad: Array = GameManager.party.squad
	for i in range(squad.size()):
		var char_id: String = str(squad[i])
		var current_hp: int = GameManager.party.get_current_hp(char_id)
		GameManager.party.set_current_hp(char_id, maxi(1, current_hp - damage), tree)
	_show_info_panel(room_name, "The party takes %d trap damage!" % damage)


func _handle_event_loot(ev: DungeonEventData, room_name: String) -> void:
	if not ev.loot_table or not GameManager.party:
		_show_info_panel(room_name, "The chest is empty.")
		return
	var items: Array = _LootGen.roll_table(ev.loot_table)
	var names: PackedStringArray = PackedStringArray()
	for i in range(items.size()):
		var item: ItemData = items[i]
		names.append("%s (%s)" % [item.display_name, GameManager.receive_item(item)])
	if items.size() > 0:
		_show_info_panel(room_name, "You open the chest and find:\n" + "\n".join(names))
	else:
		_show_info_panel(room_name, "You open the chest — it's empty.")


func _handle_event_add_item(ev: DungeonEventData, room_name: String) -> void:
	if ev.add_item_id.is_empty() or not GameManager.party:
		return
	var item: ItemData = ItemDatabase.get_item(ev.add_item_id)
	if not item:
		DebugLogger.log_warn("ADD_ITEM: item not found: %s" % ev.add_item_id, "DungeonWorld")
		return
	var qty: int = maxi(1, ev.add_item_quantity)
	var places: String = ""
	if item.is_quest_item:
		GameManager.add_quest_item(ev.add_item_id, qty)
	else:
		for i in range(qty):
			var place: String = GameManager.receive_item(item.duplicate() as ItemData)
			if not place in places:
				places += "\nIt is %s." % place
	var qty_text: String = "x%d " % qty if qty > 1 else ""
	_show_info_panel(room_name, "You found %s%s.%s" % [qty_text, item.display_name, places])


func _handle_event_unlock_recipe(ev: DungeonEventData, room_name: String) -> void:
	if ev.unlock_recipe_flag.is_empty():
		return
	GameManager.set_flag(ev.unlock_recipe_flag, true)
	var recipe_text: String = ev.unlock_recipe_name \
		if not ev.unlock_recipe_name.is_empty() else "a new recipe"
	_show_info_panel(room_name,
		"You found a worn tome.\nYou now know how to craft: %s." % recipe_text)


func _handle_event_blessing(ev: DungeonEventData, room_name: String) -> void:
	if not ev.blessing_flag.is_empty():
		GameManager.set_flag(ev.blessing_flag, true)
	var text: String = ev.blessing_text \
		if not ev.blessing_text.is_empty() else "You feel a warm, reassuring presence."
	_show_info_panel(room_name, text)


func _handle_event_hidden_passage(ev: DungeonEventData, room_name: String) -> void:
	if not ev.passage_flag.is_empty():
		GameManager.set_flag(ev.passage_flag, true)
	var text: String = ev.passage_text \
		if not ev.passage_text.is_empty() \
		else "You notice a gap behind a loose stone. A hidden passage."
	_show_info_panel(room_name, text)


func _handle_event_choice(ev: DungeonEventData, room_name: String) -> void:
	if ev.choice_options.is_empty():
		return
	_pending_choice_options.clear()
	var labels: Array = []
	for i in range(ev.choice_options.size()):
		var opt: DungeonChoiceOption = ev.choice_options[i]
		_pending_choice_options.append(opt)
		labels.append(opt.label)
	var prompt: String = ev.choice_prompt \
		if not ev.choice_prompt.is_empty() else "What do you do?"
	var panel: Node = _RoomPanel.new()
	add_child(panel)
	panel.show_choice(room_name, prompt, labels)
	_open_panel(panel)


func _do_choice_selected(idx: int) -> void:
	if idx < 0 or idx >= _pending_choice_options.size():
		_pending_choice_options.clear()
		return
	var opt: DungeonChoiceOption = _pending_choice_options[idx]
	_pending_choice_options.clear()
	_execute_actions(opt.actions)


func _execute_actions(actions: Array) -> void:
	for i in range(actions.size()):
		var action: DungeonAction = actions[i]
		match action.action_type:
			Enums.DungeonActionType.SET_STORY_FLAG:
				if not action.story_flag_key.is_empty():
					GameManager.set_flag(action.story_flag_key, action.story_flag_value)
			Enums.DungeonActionType.GIVE_ITEM:
				if not action.item_id.is_empty():
					var item: ItemData = ItemDatabase.get_item(action.item_id)
					if item and GameManager.party:
						if item.is_quest_item:
							GameManager.add_quest_item(action.item_id)
						else:
							_world_hud.say("%s: %s" % [item.display_name,
								GameManager.receive_item(item.duplicate() as ItemData)])
			Enums.DungeonActionType.GIVE_GOLD:
				if action.gold_amount > 0:
					GameManager.add_gold(action.gold_amount)
			Enums.DungeonActionType.GIVE_CLUE:
				if not action.clue_id.is_empty():
					DungeonManager.collect_clue(action.clue_id)
			Enums.DungeonActionType.SPAWN_ENCOUNTER:
				if not action.encounter_id.is_empty():
					var rd: RoomData = _find_room(_current_room_id)
					if rd:
						_start_dungeon_combat(rd, action.encounter_id)
			Enums.DungeonActionType.START_DIALOGUE:
				if not action.dialogue_npc_id.is_empty():
					_do_npc_select(action.dialogue_npc_id)
			Enums.DungeonActionType.SHOW_INSPECTION:
				_show_info_panel("", action.inspection_text)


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


# --- SAVE / RESUME A RUN ---

## Everything needed to reopen this run at the same place: the dungeon (or the
## generator recipe of a procedural one), the quest or mission, the player's
## position, cleared fights, spent rooms, loot left in rooms and shrine
## modifiers. {} when no dungeon is loaded. Read by SaveManager through
## DungeonManager.snapshot_active_run(); see docs/save-system.md.
func snapshot_run() -> Dictionary:
	if not _dungeon_data or _dungeon_id.is_empty():
		return {}
	var generator: Dictionary = {}
	if not _dungeon_data.generator_template.is_empty():
		generator = {
			"template": _dungeon_data.generator_template,
			"seed": _dungeon_data.generator_seed,
			"boss": _dungeon_data.generator_boss,
		}
	var loot: Dictionary = {}
	var loot_rooms: Array = _room_loot.keys()
	for i in range(loot_rooms.size()):
		loot[str(loot_rooms[i])] = SaveManager.pack_items(_room_loot[loot_rooms[i]])
	var open_doors: Dictionary = {}
	var door_keys: Array = _doors.keys()
	for i in range(door_keys.size()):
		var door: _DungeonDoor = _doors[door_keys[i]]
		if door.is_open():
			open_doors[door_keys[i]] = door.get_swing()
	return {
		"dungeon_id": _dungeon_id,
		"generator": generator,
		"quest_id": _quest_id,
		"mission_id": _mission_id,
		"current_room_id": _current_room_id,
		"player_position": [_player.position.x, _player.position.y, _player.position.z],
		"player_yaw": _player.rotation.y,
		"cleared": _cleared_rooms.keys(),
		"revealed": _minimap.get_revealed_ids(),
		"used": _minimap.get_used_ids(),
		"room_loot": loot,
		"left_items": _ground.snapshot(),
		"modifiers": _dungeon_modifiers.duplicate(),
		"cleared_fired": _dungeon_cleared_fired,
		"open_doors": open_doors,
		"exit_offered": _exit_offered,
		"game_before": _game_before,
	}


## Reopens a run saved by snapshot_run(). Falls back to leaving the dungeon
## when its data cannot be rebuilt.
func _resume_run(run: Dictionary) -> void:
	if not DungeonManager.restore_run_dungeon(run):
		push_error("[DungeonWorld] Cannot resume dungeon run '%s'" % str(run.get("dungeon_id", "")))
		SceneManager.pop_scene()
		return
	_quest_id = str(run.get("quest_id", ""))
	_mission_id = str(run.get("mission_id", ""))
	_game_before = run.get("game_before", {})
	_clear_rooms()
	_load_dungeon(str(run.get("dungeon_id", "")))
	if not _dungeon_data:
		push_error("[DungeonWorld] Cannot load resumed dungeon '%s'" % str(run.get("dungeon_id", "")))
		SceneManager.pop_scene()
		return
	apply_run_state(run)
	if _quest_tracker:
		_quest_tracker.setup(_quest_id)


## Applies the saved progress of a run on top of a freshly loaded dungeon.
## Split from _resume_run so GUT can call it on a loaded scene.
func apply_run_state(run: Dictionary) -> void:
	var revealed: Array = run.get("revealed", [])
	for i in range(revealed.size()):
		var rid: String = str(revealed[i])
		_reveal_room(rid)
		_minimap.reveal_room(rid)
	_restore_doors(run)
	_exit_offered = bool(run.get("exit_offered", false))
	var used: Array = run.get("used", [])
	for i in range(used.size()):
		_minimap.set_room_used(str(used[i]))
	var cleared: Array = run.get("cleared", [])
	for i in range(cleared.size()):
		var key: String = str(cleared[i])
		_cleared_rooms[key] = true
		_clear_cell_marker_for_key(key)
	var loot: Dictionary = run.get("room_loot", {})
	var loot_rooms: Array = loot.keys()
	for i in range(loot_rooms.size()):
		_room_loot[str(loot_rooms[i])] = SaveManager.unpack_items(loot[loot_rooms[i]])
	_ground.restore(run.get("left_items", {}))
	var mods: Dictionary = run.get("modifiers", {})
	var mod_keys: Array = mods.keys()
	for i in range(mod_keys.size()):
		_dungeon_modifiers[str(mod_keys[i])] = float(mods[mod_keys[i]])
	_dungeon_cleared_fired = bool(run.get("cleared_fired", false))
	# Put the party back where it stood; the room is already entered, so
	# nothing re-triggers.
	var room_id: String = str(run.get("current_room_id", ""))
	if room_id.is_empty() or not _find_room(room_id):
		return
	var pos: Array = run.get("player_position", [])
	# A run saved before the doors has positions of the wider rooms: a wall may be there now.
	if pos.size() == 3 and run.has("open_doors"):
		_player.position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
	else:
		_player.position = _room_world_pos(room_id) + Vector3(0.0, 1.0, 0.0)
	_player.rotation.y = float(run.get("player_yaw", 0.0))
	_current_room_id = room_id
	_prev_room_id = ""
	var rd: RoomData = _find_room(room_id)
	_current_cell = room_cell_at(rd.grid_position, rd.footprint, _player.position.x, _player.position.z)
	if _current_cell.x < 0:
		# The layout changed since the save (edited template): stand in the
		# saved room rather than outside every floor.
		_player.position = _room_world_pos(room_id) + Vector3(0.0, 1.0, 0.0)
		_current_cell = room_cell_at(rd.grid_position, rd.footprint, _player.position.x, _player.position.z)
	_place_party(_player.position)
	_reveal_room(room_id)
	_minimap.reveal_room(room_id)
	_minimap.set_current_room(room_id)
	_sync_follow_camera()
	_line_up_again()


## The walls of rooms just built stop no ray before the physics has run: the followers
## may have been lined up beyond one.
func _line_up_again() -> void:
	for i in range(2):
		await get_tree().physics_frame
		if not is_inside_tree():
			return
	_place_party(_player.position)


## Opens the doors the party had opened, with the room behind each. A run saved before
## doors existed has none listed: those between two rooms already entered are open.
func _restore_doors(run: Dictionary) -> void:
	var is_old_run: bool = not run.has("open_doors")
	var open_doors: Dictionary = run.get("open_doors", {})
	var entered: Array = run.get("revealed", [])
	var keys: Array = _doors.keys()
	for i in range(keys.size()):
		var door: _DungeonDoor = _doors[keys[i]]
		var was_open: bool = open_doors.has(keys[i])
		if is_old_run:
			was_open = entered.has(door.room_ids[0]) and entered.has(door.room_ids[1])
		if not was_open:
			continue
		door.open(int(open_doors.get(keys[i], 1)), false)
		for id in door.room_ids:
			_reveal_room(id)


func _clear_rooms() -> void:
	_dungeon_data    = null
	_dungeon_id      = ""
	_current_room_id = ""
	_current_cell    = Vector2i(-1, -1)
	_pending_choice_options.clear()
	_room_nodes.clear()
	_doors.clear()
	_room_doors.clear()
	_door_in_reach = null
	_sack_in_reach = false
	_shown_before_combat.clear()
	_fight_room_id = ""
	_exit_offered = false
	_cleared_rooms.clear()
	_room_loot.clear()
	_ground.clear()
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
	_secret_rooms.clear()
	_secret_locked.clear()
	_dungeon_cleared_fired = false
