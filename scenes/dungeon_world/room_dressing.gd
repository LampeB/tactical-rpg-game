class_name RoomDressing
extends RefCounted
## What stands along the walls of a dungeon room, so that it looks lived in: shelves,
## racks, tombs, jars, rubble, banners. The layout is drawn from the room's id, so a room
## is the same each time it is built (a save reopens the same one).
##
## A wall edge (16 m) has places, by their distance from its middle: two in the middle,
## left to the door when there is one, and two towards each corner. Nothing stands
## further than DEPTH from the edge: the slots of a fight and the way through stay free.
## See docs/dungeon-world-system.md, "Dressing".

const ROOM := 16.0
## From the room's edge to the inner face of its walls.
const WALL_FACE := 0.5
## Top of the floor stones.
const FLOOR_TOP := 0.05
## How far from the edge a piece may reach.
const DEPTH := 1.9
## Places along an edge. The torches hang at 4 m, above the low ones.
const MIDDLE: Array[float] = [-1.5, 1.5]
const SIDES: Array[float] = [-5.4, 5.4]
const UNDER_TORCH: Array[float] = [-3.4, 3.4]
## Height of a banner's lowest point.
const BANNER_Y := 2.35

## Size of each piece (width, height, depth), also its collision.
const SIZES: Dictionary = {
	"bookshelf": Vector3(1.7, 2.3, 0.5), "weapon_rack": Vector3(1.9, 1.6, 0.6),
	"statue": Vector3(1.0, 2.7, 0.85), "sarcophagus": Vector3(2.3, 0.95, 1.2),
	"crates": Vector3(1.8, 1.3, 1.2), "rubble": Vector3(1.6, 0.6, 1.0),
	"urns": Vector3(1.1, 0.8, 0.8), "barrel": Vector3(0.6, 0.9, 0.6),
	"bone_pile": Vector3(0.9, 0.35, 0.7), "candles": Vector3(0.6, 0.5, 0.5),
	"wall_banner": Vector3(1.4, 2.7, 0.2), "rug": Vector3(3.4, 0.0, 6.4),
}
## Things the party walks past without bumping into them.
const SOFT: Array[String] = ["bone_pile", "candles", "wall_banner", "rug"]
## The pieces of a theme: `wall` for the middle of a wall (flat ones: a fighter of the
## back row stands 1.8 m from the edge there), `side` towards the corners, `small`
## between them. Each list is dealt in a random order before a piece comes back.
const THEMES: Dictionary = {
	"study": {"wall": ["bookshelf", "bookshelf", "bookshelf", "statue"],
		"side": ["bookshelf", "bookshelf", "crates", "urns"],
		"small": ["candles", "urns", "barrel"], "rug": true},
	"armoury": {"wall": ["weapon_rack", "statue"], "side": ["crates", "weapon_rack", "crates", "statue"],
		"small": ["barrel", "barrel", "rubble", "candles"], "rug": true},
	"crypt": {"wall": ["statue", "urns"], "side": ["sarcophagus", "rubble", "sarcophagus", "statue"],
		"small": ["bone_pile", "candles", "urns"], "rug": false},
}


## Theme of a room: books where something is told, tombs or weapons where one fights.
static func theme_of(data: RoomData) -> String:
	match data.room_type:
		Enums.RoomType.EVENT, Enums.RoomType.NPC, Enums.RoomType.SHOP, Enums.RoomType.REST, \
		Enums.RoomType.ITEM_DEAL:
			return "study"
		Enums.RoomType.SHRINE, Enums.RoomType.CURE, Enums.RoomType.PASSAGE, Enums.RoomType.BOSS:
			return "crypt"
		Enums.RoomType.CHALLENGE, Enums.RoomType.VAULT, Enums.RoomType.CACHE:
			return "armoury"
	# the rest: the entrance, the exit, the crossings and the fights
	return ["armoury", "crypt"][absi(data.id.hash()) % 2]


## The pieces of a room: {piece, at: Transform3D in the room's space, side: the wall
## it stands against ("" for the floor), box: its collision (ZERO for none)}.
static func layout(data: RoomData, footprint: Vector2i, door_specs: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = data.id.hash()
	var theme: Dictionary = THEMES[theme_of(data)]
	var decks: Dictionary = {}  # list of the theme -> pieces left to deal
	if theme["rug"] and data.room_type != Enums.RoomType.NPC:  # a campfire burns there
		# 2 cm into the floor: feet do not sink in it, and no face of it is level with a stone
		var middle := Vector3((footprint.x - 1) * ROOM / 2.0, FLOOR_TOP - 0.02, (footprint.y - 1) * ROOM / 2.0)
		out.append({"piece": "rug", "at": Transform3D(Basis(Vector3.UP, PI / 2.0 * (rng.randi() % 2)), middle),
			"side": "", "box": Vector3.ZERO})
	for side: String in ["N", "S", "W", "E"]:
		var edges: int = footprint.x if side in ["N", "S"] else footprint.y
		for offset in range(edges):
			_dress_edge(out, rng, theme, decks, side, offset, edges, footprint, _has_door(door_specs, side, offset))
	return out


static func _dress_edge(out: Array[Dictionary], rng: RandomNumberGenerator, theme: Dictionary, decks: Dictionary,
		side: String, offset: int, edges: int, footprint: Vector2i, has_door: bool) -> void:
	var frame: Transform3D = _edge_frame(side, offset, footprint)
	if not has_door:
		for t in MIDDLE:
			_add(out, rng, frame, side, _deal(rng, theme, decks, "wall"), t)
	for t in SIDES:
		# a corner is shared by two edges: only the N and S ones fill it
		# (the W edge runs backwards: its +X points to the N wall)
		var along: float = -t if side == "W" else t
		var at_corner: bool = (along < 0.0 and offset == 0) or (along > 0.0 and offset == edges - 1)
		if at_corner and side in ["W", "E"]:
			continue
		_add(out, rng, frame, side, _deal(rng, theme, decks, "side"), t)
	for t in UNDER_TORCH:
		if rng.randf() < 0.7:
			_add(out, rng, frame, side, _deal(rng, theme, decks, "small"), t)
	# banners over the furniture, between the torches or beside the door
	if not has_door:
		_add(out, rng, frame, side, "wall_banner", 0.0)


## Frame of a wall edge: origin on the room's edge, in its middle, +Z into the room.
static func _edge_frame(side: String, offset: int, footprint: Vector2i) -> Transform3D:
	var half: float = ROOM / 2.0
	var along: float = offset * ROOM
	match side:
		"N":
			return Transform3D(Basis(), Vector3(along, 0.0, -half))
		"S":
			return Transform3D(Basis(Vector3.UP, PI), Vector3(along, 0.0, (footprint.y - 1) * ROOM + half))
		"W":
			return Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-half, 0.0, along))
	return Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3((footprint.x - 1) * ROOM + half, 0.0, along))


static func _add(out: Array[Dictionary], rng: RandomNumberGenerator, frame: Transform3D, side: String,
		piece: String, t: float) -> void:
	var size: Vector3 = SIZES[piece]
	var against_wall: bool = piece in ["bookshelf", "weapon_rack", "statue", "wall_banner"]
	var gap: float = 0.0 if against_wall else rng.randf_range(0.02, 0.12)
	var turn: float = 0.0 if against_wall else rng.randf_range(-0.12, 0.12)
	var shift: float = 0.0 if piece == "wall_banner" or t in UNDER_TORCH else rng.randf_range(-0.1, 0.1)
	var y: float = BANNER_Y if piece == "wall_banner" else FLOOR_TOP
	var local := Transform3D(Basis(Vector3.UP, turn), Vector3(t + shift, y, WALL_FACE + size.z / 2.0 + gap))
	out.append({"piece": piece, "at": frame * local, "side": side,
		"box": Vector3.ZERO if piece in SOFT else size})


## Next piece of a list of the theme, shuffled again each time it runs out.
static func _deal(rng: RandomNumberGenerator, theme: Dictionary, decks: Dictionary, list: String) -> String:
	if not decks.has(list) or (decks[list] as Array).is_empty():
		var deck: Array = (theme[list] as Array).duplicate()
		for i in range(deck.size() - 1, 0, -1):  # Array.shuffle() would not follow rng
			var j: int = rng.randi() % (i + 1)
			var kept: String = deck[i]
			deck[i] = deck[j]
			deck[j] = kept
		decks[list] = deck
	return (decks[list] as Array).pop_back()


static func _has_door(door_specs: Array, side: String, offset: int) -> bool:
	for i in range(door_specs.size()):
		if str(door_specs[i].get("side", "")) == side and int(door_specs[i].get("offset", 0)) == offset:
			return true
	return false
