extends Node3D
## Walkable 3D hub (decision 2026-12-21-3d-hub-in-alpha): a town's market
## square (Thomas, 2026-12-22 and 2026-12-23) closed by walk-in houses, built
## from VoxelGen assets (assets/voxelgen/village/),
## walked in third person like the dungeon (same player body and follow
## camera). Each service is a station on the square: walk up to it and press
## E. Esc opens the game menu (party, inventory, save, load, settings, quit).
## The first town is this scene; the others extend this script and override
## the functions of "The town" (tarvil.gd).
## See docs/hub-and-missions.md, "3D hub".

const _FollowCamera   = preload("res://scenes/dungeon_world/follow_camera.gd")
const _GameMenuScene  = preload("res://scenes/menus/game_menu.tscn")
const _HouseBuilder   = preload("res://scenes/hub/house_builder.gd")

const VILLAGE_DIR := "res://assets/voxelgen/village/"
const KIT_DIR := "res://assets/voxelgen/kit/"
## Things of the square that are scenes of the game, by asset name.
const OWN_SCENES := {"map_table": "res://scenes/hub/departure/map_table.tscn"}
const SHOP_ID := "merchant_general"
const STATION_ID := "blacksmith"
## How close the leader must stand to a station to use it.
const INTERACT_RADIUS := 2.6
## The market square (cobbles) is PLAZA_HALF around the origin, closed by a
## ring of houses (RING_DEPTH deep) with a street leaving from the middle of
## each side. Each street runs between two more houses to a house at its end,
## and is blocked by carts and crates BLOCK_AT metres from the centre.
const PLAZA_HALF := 12.0
const RING_DEPTH := 6.0
const STREET_HALF := 2.0
const STREET_END := 26.0
const BLOCK_AT := 20.5
## Half-size of the whole town (ground collision); the party stays in the
## square and the street ends.
const HALF_SIZE := 32.0
const TILE := 2.0
## Where the party starts: in the west street, facing the square (+X).
const SPAWN := Vector3(-15.0, 0.0, 0.0)
## Late sun from behind the great tree: its shade and its spots of light fall on the
## square, and the leaves are lit through. GreatTreeLeaves.SUN_SLANT follows this angle.
const SUN_ANGLES := Vector3(deg_to_rad(-52.0), deg_to_rad(142.0), 0.0)
## Heard from the middle of the terrace.
const TAVERN_SOUND_AT := Vector3(5.0, 0.0, -7.5)
## A breeze in the streets, on hair and clothes, the way the leaves go.
const WIND := Vector3(2.2, 0.0, 0.6)
## Metres in front of the camera with shadows: past the square's far side, no further, so
## that the spots of light stay sharp.
const SHADOW_REACH := 38.0
## Follow camera distance while the leader is inside a house (rooms are
## about 5.5 m deep, the outdoor distance is 5 m).
const INDOOR_CAMERA_DISTANCE := 2.5

## Stations: id, label shown in the prompt, VoxelGen asset, position, yaw
## (the asset's front is +Z; yaw turns it towards the square), collision box
## (asset-local width, height, depth) and, for a stall, its keeper (a VoxelGen
## NPC standing behind it).
const STATIONS: Array = [
	{"id": "departure", "label": "Departure table", "asset": "map_table",
		"pos": Vector3(-7.0, 0.0, -9.0), "yaw": 0.0, "box": Vector3(2.3, 1.0, 1.45)},
	{"id": "merchant", "label": "Merchant", "asset": "market_stall",
		"pos": Vector3(10.0, 0.0, -6.0), "yaw": -PI / 2.0, "box": Vector3(2.5, 1.0, 1.3),
		"keeper": "keeper_merchant"},
	{"id": "weaver", "label": "Weaver (backpacks)", "asset": "tailor_stall",
		"pos": Vector3(10.0, 0.0, 7.0), "yaw": -PI / 2.0, "box": Vector3(2.5, 1.0, 1.3),
		"keeper": "keeper_weaver"},
	{"id": "doctor", "label": "Doctor (heal the party)", "asset": "herb_stall",
		"pos": Vector3(7.0, 0.0, 10.0), "yaw": PI, "box": Vector3(2.5, 1.0, 1.3),
		"keeper": "keeper_doctor"},
	{"id": "blacksmith", "label": "Blacksmith", "asset": "forge",
		"pos": Vector3(-7.5, 0.0, 10.0), "yaw": PI, "box": Vector3(2.7, 1.0, 1.6),
		"keeper": "keeper_smith"},
	{"id": "party", "label": "Party camp", "asset": "campfire",
		"pos": Vector3(-5.0, 0.0, 3.0), "yaw": 0.0, "box": Vector3(1.2, 0.5, 1.2)},
]
## A keeper stands this far behind its stall (asset-local -Z).
const KEEPER_BACK := 1.2
const KEEPER_BOX := Vector3(0.6, 1.8, 0.6)

## Scenery: asset, position, yaw, collision box (width, height, depth).
## Market life on the square (kept clear of the doors), and the carts and
## crates that block the streets.
const SCENERY: Array = [
	{"asset": "notice_board", "pos": Vector3(-7.0, 0.0, -10.7), "yaw": 0.0, "box": Vector3(2.1, 2.4, 0.4)},
	{"asset": "signpost", "pos": Vector3(-10.0, 0.0, -3.0), "yaw": PI / 2.0, "box": Vector3(0.6, 2.4, 0.6)},
	{"asset": "fountain", "pos": Vector3(0.0, 0.0, 0.0), "yaw": 0.0, "box": Vector3(3.9, 1.0, 3.9)},
	{"asset": "well", "pos": Vector3(-3.1, 0.0, 10.2), "yaw": 0.0, "box": Vector3(1.8, 1.0, 1.8)},
	{"asset": "crates", "pos": Vector3(-10.9, 0.0, -10.9), "yaw": 0.0, "box": Vector3(1.8, 1.3, 1.2)},
	{"asset": "crates", "pos": Vector3(11.0, 0.0, 11.0), "yaw": 0.0, "box": Vector3(1.8, 1.3, 1.2)},
	{"asset": "cart", "pos": Vector3(-10.2, 0.0, 6.0), "yaw": PI / 2.0, "box": Vector3(3.0, 1.4, 1.6)},
	# the tavern, its terrace under the great tree (tables: TERRACE_TABLES)
	{"asset": "great_tree", "pos": Vector3(5.4, 0.0, -5.2), "yaw": 0.0, "box": Vector3(1.3, 4.0, 1.3)},
	{"asset": "tavern_sign", "pos": Vector3(6.3, 2.2, -11.4), "yaw": 0.0, "box": Vector3.ZERO},
	{"asset": "barrel", "pos": Vector3(8.3, 0.0, -11.3), "yaw": 0.0, "box": Vector3(0.6, 0.9, 0.6)},
	{"asset": "barrel", "pos": Vector3(9.0, 0.0, -11.5), "yaw": 1.0, "box": Vector3(0.6, 0.9, 0.6)},
	# lamps where the streets meet the square, flowers beside the doors
	{"asset": "lamp_post", "pos": Vector3(-2.7, 0.0, -11.3), "yaw": 0.0, "box": Vector3(0.5, 3.0, 0.5)},
	{"asset": "lamp_post", "pos": Vector3(2.7, 0.0, 11.3), "yaw": 0.0, "box": Vector3(0.5, 3.0, 0.5)},
	{"asset": "lamp_post", "pos": Vector3(11.3, 0.0, 2.6), "yaw": 0.0, "box": Vector3(0.5, 3.0, 0.5)},
	{"asset": "lamp_post", "pos": Vector3(-11.3, 0.0, -2.6), "yaw": 0.0, "box": Vector3(0.5, 3.0, 0.5)},
	{"asset": "flower_box", "pos": Vector3(3.5, 0.0, -11.7), "yaw": 0.0, "box": Vector3(1.2, 0.5, 0.4)},
	{"asset": "flower_box", "pos": Vector3(6.6, 0.0, -11.7), "yaw": 0.0, "box": Vector3(1.2, 0.5, 0.4)},
	{"asset": "flower_box", "pos": Vector3(3.6, 0.0, 11.7), "yaw": PI, "box": Vector3(1.2, 0.5, 0.4)},
	{"asset": "flower_box", "pos": Vector3(-11.7, 0.0, 1.6), "yaw": PI / 2.0, "box": Vector3(1.2, 0.5, 0.4)},
	{"asset": "flower_box", "pos": Vector3(11.7, 0.0, 3.8), "yaw": -PI / 2.0, "box": Vector3(1.2, 0.5, 0.4)},
	{"asset": "barrel", "pos": Vector3(11.0, 0.0, 1.0), "yaw": 0.0, "box": Vector3(0.6, 0.9, 0.6)},
	{"asset": "tree", "pos": Vector3(-8.5, 0.0, -7.0), "yaw": 1.2, "box": Vector3(0.7, 3.0, 0.7)},
	# street blockers
	{"asset": "cart", "pos": Vector3(0.0, 0.0, -21.5), "yaw": 0.15, "box": Vector3(3.0, 1.4, 1.6)},
	{"asset": "crates", "pos": Vector3(1.0, 0.0, 22.0), "yaw": 3.0, "box": Vector3(1.8, 1.3, 1.2)},
	{"asset": "cart", "pos": Vector3(-0.3, 0.0, 23.5), "yaw": 3.3, "box": Vector3(3.0, 1.4, 1.6)},
	{"asset": "cart", "pos": Vector3(21.5, 0.0, 0.0), "yaw": PI / 2.0 + 0.1, "box": Vector3(3.0, 1.4, 1.6)},
	{"asset": "crates", "pos": Vector3(-21.5, 0.0, -0.6), "yaw": PI / 2.0, "box": Vector3(1.8, 1.3, 1.2)},
	{"asset": "barrel", "pos": Vector3(-21.2, 0.0, 1.3), "yaw": 0.0, "box": Vector3(0.6, 0.9, 0.6)},
]

## Tables of the tavern's terrace: position, yaw and seats ("bench" on the two long
## sides, "chair" at the four corners of them).
const TERRACE_TABLES: Array = [
	{"pos": Vector3(3.0, 0.0, -8.6), "yaw": 0.12, "seat": "bench"},
	{"pos": Vector3(7.6, 0.0, -8.7), "yaw": -0.1, "seat": "chair"},
	{"pos": Vector3(2.7, 0.0, -5.4), "yaw": PI / 2.0 + 0.1, "seat": "chair"},
	{"pos": Vector3(6.2, 0.0, -2.1), "yaw": 0.2, "seat": "bench"},
]
## Collision that keeps the follow camera under the lowest leaves of the great tree.
const FOLIAGE_POS := Vector3(5.25, 4.7, -5.1)
const FOLIAGE_BOX := Vector3(11.4, 0.2, 12.0)

@onready var _camera: Camera3D = $Camera3D
@onready var _player: CharacterBody3D = $HubPlayer

var _follow_cam = _FollowCamera.new()
## Collision of the whole village (ground, walls, buildings), layer 1.
var _body: StaticBody3D = null
## Loaded village assets by name.
var _scenes: Dictionary = {}
## Built houses (HouseBuilder.build results), see _update_houses().
var _houses: Array[Dictionary] = []
## True while the leader is inside a house (set by _update_houses()).
var _in_house: bool = false
var _game_menu: CanvasLayer = null
var _world_hud: WorldHud = null
var _gold_label: Label = null
var _keepers: Dictionary = {}  ## asset -> the keeper of a stall
## Station id the leader stands at, "" when none.
var _near_station: String = ""
var _prompt_station: String = ""  ## the one the prompt tells; "" to write it again


func _ready() -> void:
	_ensure_party_initialized()
	Towns.arrive(_get_town_id())
	_setup_environment()
	_build_village()
	_setup_ui()
	_game_menu = _GameMenuScene.instantiate()
	add_child(_game_menu)
	_game_menu.can_open = _is_live
	_game_menu.closed.connect(func() -> void: _prompt_station = "")  # its key may have changed
	_player.refresh_visuals()
	_player.rotation.y = _get_spawn_yaw()
	_player.position = _get_spawn() + Vector3(0.0, 1.0, 0.0)
	_player.teleport_party(_player.position, -_player.global_transform.basis.z)
	_camera.fov = 75.0
	_camera.near = 0.05
	_camera.make_current()
	_follow_cam.sync(_camera, _player)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_refresh_gold()
	AudioManager.enter_place("town")
	AudioManager.set_surroundings(_get_surroundings())
	_resume_saved_dungeon()


# =============================================================
# The town: what another town changes
# =============================================================

func _get_town_id() -> String:
	return Towns.FIRST


func _get_spawn() -> Vector3:
	return SPAWN


func _get_spawn_yaw() -> float:
	return -PI / 2.0


func _get_stations() -> Array:
	return STATIONS


func _get_scenery() -> Array:
	return SCENERY + terrace()


func _get_house_specs() -> Array[Dictionary]:
	return house_specs()


## Ways out of the square, each closed by an invisible wall BLOCK_AT metres away.
func _get_streets() -> Array[Vector3]:
	return [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]


func _get_ground_kind(x: float, z: float) -> String:
	return ground_kind(x, z)


# =============================================================
# Life of the scene
# =============================================================

## A save made inside a dungeon reopens it on load, at the same place
## (docs/save-system.md, "Dungeon run"). Leaving it returns here.
func _resume_saved_dungeon() -> void:
	var run: Dictionary = DungeonManager.take_pending_run()
	if run.is_empty():
		return
	SceneManager.push_scene("res://scenes/dungeon_world/dungeon_world.tscn", {"resume_run": run})


## When hub.tscn runs alone (F6, no main-menu New Game), start a game.
func _ensure_party_initialized() -> void:
	if GameManager.party == null or GameManager.party.roster.is_empty():
		GameManager.new_game()
		DebugLogger.log_info("Auto-initialized new game (no party found)", "Hub")


func _enter_tree() -> void:
	LoosePieces.wind = WIND


func _exit_tree() -> void:
	LoosePieces.wind = Vector3.ZERO


## Back from a pushed screen (shop, board, dungeon...): refresh and resume.
func receive_data(data: Dictionary) -> void:
	_refresh_gold()
	AudioManager.enter_place("town")
	AudioManager.set_surroundings(_get_surroundings())
	if data.has("mission_done"):
		var mission: MissionData = MissionDatabase.get_mission(data["mission_done"])
		var pay: String = "%d gold" % int(data.get("gold", 0))
		var items: Array = data.get("items", [])
		for i in range(items.size()):
			pay += " and " + items[i].display_name
		_world_hud.say("%s: done, %s earned" % [mission.display_name, pay])
	if data.has("first_visit"):
		var town: String = Towns.get_current().display_name
		_world_hud.say("%s. The departure table can now teleport you here." % town
			if data["first_visit"] else town)
	if data.has("party_fell"):
		_world_hud.say("The party fell. It is back as it was before it left.")
	_player.refresh_visuals()
	_player.set_physics_process(true)


func _process(_delta: float) -> void:
	_update_houses()
	var at: Vector3 = _player.global_position
	_player.floor_kind = floor_kind(_get_ground_kind(at.x, at.z), _in_house)
	_follow_cam.sync(_camera, _player,
		INDOOR_CAMERA_DISTANCE if _in_house else _FollowCamera.DISTANCE)
	# Only while the hub is the live scene: during the fade to a pushed screen
	# (a station) the hub is still in the tree and must not grab the cursor back.
	if not wants_captured_cursor():
		if _world_hud:
			_world_hud.hide_prompt()
		return
	# Same self-healing capture as the dungeon: the game menu pauses the tree,
	# so this only runs once play has resumed.
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# no station through a wall: none is offered from inside a house
	_near_station = "" if _in_house else nearest_station(_player.global_position)
	if _world_hud:
		_show_prompt(_near_station)


## Tells the station in reach; "" hides the prompt.
func _show_prompt(station: String) -> void:
	if station.is_empty():
		_world_hud.hide_prompt()
	elif _prompt_station != station or not _world_hud.is_prompting():
		_prompt_station = station
		_world_hud.show_prompt(station_label(station))
		_greet(str(_station(station).get("keeper", "")))


## The keeper of a stall welcomes the leader.
func _greet(keeper: String) -> void:
	var face: FaceMotion = FaceMotion.of(_keepers.get(keeper))
	if face:
		face.greet()


## The hub holds the cursor only while it is the current scene and no
## transition runs (not during the fade to a station's screen).
func wants_captured_cursor() -> bool:
	return _is_live() and not (_game_menu and _game_menu.is_open())


## True while the hub is the current scene and no transition runs.
func _is_live() -> bool:
	return is_inside_tree() and get_tree().current_scene == self \
		and not SceneManager.is_transitioning()


func _unhandled_input(event: InputEvent) -> void:
	# The menu frees the cursor itself and ignores the release of this Esc.
	if event.is_action_pressed("escape") and _is_live():
		if _game_menu:
			_game_menu.toggle()
		return
	if event.is_action_pressed("interact") and not _near_station.is_empty() and _is_live():
		use_station(_near_station)


# =============================================================
# Stations
# =============================================================

func station_world_position(id: String) -> Vector3:
	var st: Dictionary = _station(id)
	if st.is_empty():
		return Vector3(99999.0, 0.0, 99999.0)
	return st["pos"]


func station_label(id: String) -> String:
	return str(_station(id).get("label", ""))


## Id of the station within INTERACT_RADIUS of pos (ground plane), the
## nearest one if several, "" when none.
func nearest_station(pos: Vector3) -> String:
	var best: String = ""
	var best_dist: float = INTERACT_RADIUS
	var stations: Array = _get_stations()
	for i in range(stations.size()):
		var st: Dictionary = stations[i]
		var at: Vector3 = st["pos"]
		var dist: float = Vector2(at.x - pos.x, at.z - pos.z).length()
		if dist <= best_dist:
			best_dist = dist
			best = str(st["id"])
	return best


## Opens a station's service.
func use_station(id: String) -> void:
	if id != "doctor":
		# The pushed screens are mouse-driven; _process captures it again
		# once the hub is back.
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	match id:
		"departure":
			SceneManager.push_scene("res://scenes/hub/departure/departure_table.tscn")
		"merchant":
			SceneManager.push_scene("res://scenes/shop/shop_ui.tscn", {"shop_id": SHOP_ID})
		"blacksmith":
			SceneManager.push_scene("res://scenes/crafting/crafting_ui.tscn", {"station_id": STATION_ID})
		"weaver":
			SceneManager.push_scene("res://scenes/dialogue/dialogue_ui.tscn", {"npc_id": "weaver"})
		"party":
			_game_menu.toggle()
		"doctor":
			_heal_party()
		_:
			push_warning("[Hub] Unknown station '%s'" % id)


func _heal_party() -> void:
	if not GameManager.party:
		return
	var tree: PassiveTreeData = PassiveTreeDatabase.get_passive_tree()
	var squad: Array = GameManager.party.squad
	for i in range(squad.size()):
		var character_id: String = squad[i]
		GameManager.party.set_current_hp(character_id, GameManager.party.get_max_hp(character_id, tree), tree)
		GameManager.party.set_current_mp(character_id, GameManager.party.get_max_mp(character_id, tree), tree)
	_world_hud.say("Doctor: %d party members fully restored." % squad.size())


func _station(id: String) -> Dictionary:
	var stations: Array = _get_stations()
	for i in range(stations.size()):
		var st: Dictionary = stations[i]
		if st["id"] == id:
			return st
	return {}


# =============================================================
# Building
# =============================================================

func _build_village() -> void:
	_body = StaticBody3D.new()
	add_child(_body)
	_build_ground()
	var specs: Array[Dictionary] = _get_house_specs()
	for i in range(specs.size()):
		_houses.append(_HouseBuilder.build(self, _body, specs[i]))
	# invisible walls behind the street blockers
	for dir in _get_streets():
		var across_x: bool = dir.z != 0.0
		var size := Vector3(STREET_HALF * 2.0, 4.0, 0.5) if across_x else Vector3(0.5, 4.0, STREET_HALF * 2.0)
		_add_box(dir * BLOCK_AT + Vector3(0.0, 2.0, 0.0), size, 0.0)
	var scenery: Array = _get_scenery()
	for i in range(scenery.size()):
		var it: Dictionary = scenery[i]
		_place(str(it["asset"]), it["pos"], float(it["yaw"]), it["box"])
		if it["asset"] == "great_tree":
			_add_box(FOLIAGE_POS, FOLIAGE_BOX, 0.0)
			var leaves := GreatTreeLeaves.new()
			leaves.position = it["pos"]
			leaves.rotation.y = it["yaw"]
			add_child(leaves)
	var stations: Array = _get_stations()
	for i in range(stations.size()):
		var st: Dictionary = stations[i]
		_place(str(st["asset"]), st["pos"], float(st["yaw"]), st["box"])
		if st.has("keeper"):
			_place(str(st["keeper"]), keeper_position(st), float(st["yaw"]), KEEPER_BOX)
	_add_sounds()


## What is heard from a place where nothing stands: the voices of the terrace.
func _add_sounds() -> void:
	_add_sound("tavern", TAVERN_SOUND_AT)


func _add_sound(kind: String, at: Vector3) -> void:
	var spot: SoundSpot = SoundSpot.make(kind)
	spot.position += at
	add_child(spot)


## Distant sounds of the town, a key of AudioManager.SURROUNDINGS ("" for none).
func _get_surroundings() -> String:
	return ""


## The terrace as scenery: each table of TERRACE_TABLES and its seats.
static func terrace() -> Array:
	var out: Array = []
	for i in range(TERRACE_TABLES.size()):
		var table: Dictionary = TERRACE_TABLES[i]
		var pos: Vector3 = table["pos"]
		var yaw: float = table["yaw"]
		out.append({"asset": "tavern_table", "pos": pos, "yaw": yaw, "box": Vector3(1.85, 0.8, 0.85)})
		for side: float in [-1.0, 1.0]:
			# a seat faces the table: its front is +Z
			var turn: float = yaw + (0.0 if side < 0.0 else PI)
			if table["seat"] == "bench":
				out.append({"asset": "tavern_bench", "pos": pos + Basis(Vector3.UP, yaw) * Vector3(0.0, 0.0, side * 0.72),
					"yaw": turn, "box": Vector3(1.7, 0.5, 0.3)})
				continue
			for end: float in [-0.45, 0.45]:
				# pushed back and turned a little, as if someone had just stood up
				var at := Vector3(end, 0.0, side * (0.72 + 0.12 * absf(end + side * 0.45)))
				out.append({"asset": "tavern_chair", "pos": pos + Basis(Vector3.UP, yaw) * at,
					"yaw": turn + end * 0.5, "box": Vector3(0.45, 0.9, 0.45)})
	return out


## Where a stall's keeper stands: behind the stall, facing the same way.
static func keeper_position(st: Dictionary) -> Vector3:
	return (st["pos"] as Vector3) + Basis(Vector3.UP, float(st["yaw"])) * Vector3(0.0, 0.0, -KEEPER_BACK)


## The town's houses: the ring round the square (fronts on the square, a
## street gap in the middle of each side), then two houses along each street
## and one closing its end (fronts on the street). Only the ring houses whose
## front opens on the square have a door; the four corner houses (their front
## is against the next house) and the street houses (beyond the blockers)
## are closed facades.
static func house_specs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ring_c: float = PLAZA_HALF + RING_DEPTH / 2.0
	var depth: int = _HouseBuilder.DEPTH_CELLS
	# widths in cells along each half side: 16 m on N/S (corners included), 10 m on W/E
	var long_side: Array = [[-15.0, 3], [-10.0, 2], [-5.0, 3], [5.0, 3], [10.0, 2], [15.0, 3]]
	var short_side: Array = [[-9.0, 3], [-4.0, 2], [4.0, 2], [9.0, 3]]
	var n: int = 0
	for e in long_side:
		var floors: int = 1 + (n % 3 + 1) % 2
		var door: bool = absf(e[0]) < PLAZA_HALF
		out.append(_spec(Vector3(e[0], 0.0, -ring_c), 0.0, Vector2i(e[1], depth), floors, n, door))
		out.append(_spec(Vector3(-e[0], 0.0, ring_c), PI, Vector2i(e[1], depth), 3 - floors, n + 1, door))
		n += 2
	for e in short_side:
		var floors: int = 1 + n % 2
		out.append(_spec(Vector3(-ring_c, 0.0, -e[0]), PI / 2.0, Vector2i(e[1], depth), floors, n, true))
		out.append(_spec(Vector3(ring_c, 0.0, e[0]), -PI / 2.0, Vector2i(e[1], depth), 3 - floors, n + 1, true))
		n += 2
	# streets: flanking houses face the street, the end house faces the square
	var flank_c: float = PLAZA_HALF + RING_DEPTH + 4.0
	var end_c: float = STREET_END + 3.0
	for k in range(4):
		var yaw: float = k * PI / 2.0
		var rot := Basis(Vector3.UP, yaw)
		# in this street's frame the street runs towards -Z, the square is +Z
		out.append(_spec(rot * Vector3(-5.0, 0.0, -flank_c), yaw + PI / 2.0, Vector2i(4, depth), 2, n, false))
		out.append(_spec(rot * Vector3(5.0, 0.0, -flank_c), yaw - PI / 2.0, Vector2i(4, depth), 1 + k % 2, n + 1, false))
		out.append(_spec(rot * Vector3(0.0, 0.0, -end_c), yaw, Vector2i(4, depth), 2, n + 2, false))
		n += 3
	return out


static func _spec(pos: Vector3, yaw: float, cells: Vector2i, floors: int, house_seed: int,
		door: bool) -> Dictionary:
	return {"pos": pos, "yaw": yaw, "cells": cells, "floors": floors, "seed": house_seed,
		"door": door}


## Whether the leader is inside a house. Houses stay whole (roof and upper
## storey visible, Thomas 2026-12-23); inside, the camera comes in to
## INDOOR_CAMERA_DISTANCE and the ceiling collision keeps it in the room.
func _update_houses() -> void:
	var at: Vector3 = _player.global_position
	_in_house = false
	for i in range(_houses.size()):
		if _HouseBuilder.inside(_houses[i], at):
			_in_house = true
			return


## Ground tiles (one MultiMesh per file) over one flat collision slab:
## cobbles on the square, dirt in the streets.
func _build_ground() -> void:
	var by_kind: Dictionary = {"cobble_tile": [], "path_tile": []}
	var steps: int = int(HALF_SIZE * 2.0 / TILE)
	for ix in range(steps):
		for iz in range(steps):
			var x: float = -HALF_SIZE + TILE * (ix + 0.5)
			var z: float = -HALF_SIZE + TILE * (iz + 0.5)
			var kind: String = _get_ground_kind(x, z)
			if kind != "":
				var y: float = -0.25 + (StonePattern.RELIEF if kind == "cobble_tile" else 0.0)
				(by_kind[kind] as Array).append(Transform3D(Basis(), Vector3(x, y, z)))
	for kind in by_kind:
		var by_file: Dictionary = StonePattern.split(str(kind), by_kind[kind])
		for file in by_file:
			var places: Array[Transform3D] = []
			places.assign(by_file[file])
			_multimesh(str(file), places)
	_add_box(Vector3(0.0, -0.5, 0.0), Vector3(HALF_SIZE * 2.0, 1.0, HALF_SIZE * 2.0), 0.0)


## What the party walks on, on a kind of ground tile: planks in a house, dirt
## in the streets, else cobbles.
static func floor_kind(ground: String, in_house: bool) -> StringName:
	if in_house:
		return Footsteps.WOOD
	return Footsteps.DIRT if ground == "path_tile" else Footsteps.STONE


## Ground tile at (x, z): cobbles on the square, dirt in the four streets up
## to the house at their end, "" under the houses (they have plank floors).
static func ground_kind(x: float, z: float) -> String:
	if absf(x) < PLAZA_HALF and absf(z) < PLAZA_HALF:
		return "cobble_tile"
	var along: float = maxf(absf(x), absf(z))
	var across: float = minf(absf(x), absf(z))
	if across < STREET_HALF and along < STREET_END:
		return "path_tile"
	return ""


## One instance of a village (or kit) asset, with a collision box (none when ZERO).
func _place(asset: String, pos: Vector3, yaw: float, box: Vector3) -> void:
	var packed: PackedScene = _scene(asset)
	if packed:
		var node: Node3D = packed.instantiate() as Node3D
		node.position = pos
		node.rotation.y = yaw
		VoxelFlame.light_piece(asset, node)
		if asset == "fountain":
			FountainWater.fill(node)
		SoundSpot.give_sound(asset, node)
		if asset.begins_with("keeper_"):
			VoxelGenModel.bring_to_life(node)
			_keepers[asset] = node
		add_child(node)
	if box != Vector3.ZERO:
		_add_box(pos + Vector3(0.0, box.y / 2.0, 0.0), box, yaw)


func _add_box(pos: Vector3, size: Vector3, yaw: float) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = pos
	col.rotation.y = yaw
	_body.add_child(col)


func _multimesh(asset: String, xforms: Array[Transform3D]) -> void:
	var mesh: Mesh = _mesh(asset)
	if mesh == null or xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	var inst := MultiMeshInstance3D.new()
	inst.name = "Village_" + asset
	inst.multimesh = mm
	add_child(inst)


func _mesh(asset: String) -> Mesh:
	var packed: PackedScene = _scene(asset)
	if packed == null:
		return null
	var node: Node = packed.instantiate()
	var found: Array[Node] = node.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = (found[0] as MeshInstance3D).mesh if not found.is_empty() else null
	node.free()
	return mesh


## Village assets first, then the dungeon kit (the campfire).
func _scene(asset: String) -> PackedScene:
	if _scenes.has(asset):
		return _scenes[asset]
	var packed: PackedScene = load(OWN_SCENES[asset]) if OWN_SCENES.has(asset) else null
	for dir in [VILLAGE_DIR, KIT_DIR]:
		var path: String = str(dir) + asset + ".glb"
		if ResourceLoader.exists(path):
			packed = load(path) as PackedScene
			break
	if packed == null:
		DebugLogger.log_warn("missing village asset: %s" % asset, "Hub")
	_scenes[asset] = packed
	return packed


## Late-afternoon daylight: a warm sun with shadows, a sky-blue background.
func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.68, 0.82)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.74)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = SUN_ANGLES
	sun.light_color = Color(1.0, 0.9, 0.75)
	sun.light_energy = 1.9
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = SHADOW_REACH
	sun.shadow_blur = 0.7
	add_child(sun)


func _setup_ui() -> void:
	_world_hud = WorldHud.new()
	add_child(_world_hud)
	_gold_label = CampKit.gold_label()
	_world_hud.add_child(_gold_label)
	EventBus.gold_changed.connect(func(_amount: int) -> void: _refresh_gold())


func _refresh_gold() -> void:
	if _gold_label:
		_gold_label.text = "%d gold" % GameManager.gold
