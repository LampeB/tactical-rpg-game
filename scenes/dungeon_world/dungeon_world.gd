extends Node3D
## Root scene for the 3D isometric dungeon world (Milestone 1: Navigation Shell).
## Loads DungeonData, spawns RoomInstance nodes on a grid, reveals rooms as the player enters.
## Hub launches via SceneManager.push_scene with {dungeon_id, quest_id} data dict.
## For F6 testing: set debug_dungeon_id in the editor and run the scene directly.

const _RoomInstance        = preload("res://scenes/dungeon_world/room_instance.tscn")
const _DungeonCombatBridge = preload("res://scenes/dungeon_world/dungeon_combat_bridge.gd")
const ROOM_SIZE  := 24.0
## Camera sits at target + this offset for clean isometric framing (50/sqrt(3) ≈ 28.87).
const CAM_OFFSET := Vector3(28.87, 28.87, 28.87)

@export var debug_dungeon_id: String = "atalake_manor"

## Registered once across scene reloads so global_shader_parameter_add is only called once.
static var _wall_shader_param_registered: bool = false

@onready var _camera:        Camera3D     = $Camera3D
@onready var _player:        CharacterBody3D = $DungeonPlayer
@onready var _minimap:       Control      = $DungeonMinimapLayer/DungeonMinimap
@onready var _minimap_layer: CanvasLayer  = $DungeonMinimapLayer

var _dungeon_data:    DungeonData = null
var _current_room_id: String     = ""
var _room_nodes:      Dictionary = {}
var _room_grid:       Node3D     = null
var _cleared_rooms:   Dictionary = {}  # room_id → true for rooms where combat was completed
var _combat_bridge:   Node       = null


func _ready() -> void:
	_setup_camera()
	_setup_environment()
	if not debug_dungeon_id.is_empty():
		_load_dungeon(debug_dungeon_id)


func receive_data(data: Dictionary) -> void:
	var dungeon_id: String = str(data.get("dungeon_id", ""))
	if dungeon_id.is_empty():
		return
	_clear_rooms()
	_load_dungeon(dungeon_id)


func _process(delta: float) -> void:
	# Lerp camera to follow player.
	var target: Vector3 = _player.position + CAM_OFFSET
	_camera.position = _camera.position.lerp(target, 10.0 * delta)
	_check_room_entry()
	RenderingServer.global_shader_parameter_set("dungeon_player_pos", _player.global_position)


# --- setup ---

func _setup_camera() -> void:
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 20.0
	_camera.rotation_degrees = Vector3(-35.264, 45.0, 0.0)
	_camera.position = CAM_OFFSET
	_camera.make_current()


func _setup_environment() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.03, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.05, 0.04, 0.07)
	env.ambient_light_energy = 0.40
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	if not _wall_shader_param_registered:
		RenderingServer.global_shader_parameter_add(
			"dungeon_player_pos", RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3.ZERO
		)
		_wall_shader_param_registered = true


# --- dungeon loading ---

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


## Check every frame if the player has stepped into a new room cell; reveal it if so.
## Combat rooms trigger a DungeonCombatBridge if not already cleared.
func _check_room_entry() -> void:
	if not _dungeon_data or _combat_bridge:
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
				_current_room_id = rd.id
				_reveal_room(rd.id)
				_minimap.reveal_room(rd.id)
				_minimap.set_current_room(rd.id)
				# Start dungeon combat for uncleared COMBAT/BOSS rooms.
				var is_combat: bool = (
					rd.room_type == Enums.RoomType.COMBAT
					or rd.room_type == Enums.RoomType.BOSS
				)
				if is_combat and not _cleared_rooms.has(rd.id) and not rd.encounter_id.is_empty():
					_start_dungeon_combat(rd)
			return


func _start_dungeon_combat(rd: RoomData) -> void:
	var room_node: Node3D = _room_nodes.get(rd.id) as Node3D
	if not room_node:
		push_error("[DungeonWorld] Room node not found for combat: %s" % rd.id)
		return

	_combat_bridge = _DungeonCombatBridge.new()
	add_child(_combat_bridge)
	_combat_bridge.room_node      = room_node
	_combat_bridge.dungeon_camera = _camera
	_combat_bridge.dungeon_player = _player
	_combat_bridge.minimap_layer  = _minimap_layer
	_combat_bridge.combat_ended.connect(_on_combat_ended.bind(rd.id))
	_combat_bridge.start(rd.encounter_id)


func _on_combat_ended(result: Dictionary, room_id: String) -> void:
	if result.get("victory", false):
		_cleared_rooms[room_id] = true
	if _combat_bridge and is_instance_valid(_combat_bridge):
		_combat_bridge.queue_free()
	_combat_bridge = null


func _clear_rooms() -> void:
	_dungeon_data    = null
	_current_room_id = ""
	_room_nodes.clear()
	_cleared_rooms.clear()
	if _combat_bridge and is_instance_valid(_combat_bridge):
		_combat_bridge.queue_free()
	_combat_bridge = null
	if _room_grid and is_instance_valid(_room_grid):
		_room_grid.queue_free()
	_room_grid = null
