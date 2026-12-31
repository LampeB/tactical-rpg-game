class_name StonePattern
extends RefCounted
## Which piece of the big stone pattern goes where.
##
## The floors, walls and ceilings of the dungeon and the cobbles of the towns are drawn by
## VoxelGen (library/stonework.py) on one seamless pattern, cut into 2 m pieces: a stone
## crosses from a piece to the next. A piece is chosen by its place, and floor pieces are
## never turned, or the stones would not meet.

const STEP := 2.0
## A stone of the ground may stick out by this much: the pieces are laid that much higher, so
## that the party walks at the height of the level stones.
const RELIEF := 1.0 / 32.0
## Pieces along each side before the pattern loops.
const GROUND_LOOP := 3
const WALL_LOOP := 4
const GROUNDS: Array[String] = ["floor_tile", "ceiling_tile", "cobble_tile"]
const WALLS: Array[String] = ["wall_segment", "wall_upper"]


## The file of `piece` at `at`, for instance "floor_tile" -> "floor_tile_0_2". A piece that
## is not cut from the pattern keeps its name.
static func piece_at(piece: String, at: Transform3D) -> String:
	if piece in GROUNDS:
		return "%s_%d_%d" % [piece, _slot(at.origin.x, GROUND_LOOP), _slot(at.origin.z, GROUND_LOOP)]
	if piece in WALLS:
		return "%s_%d" % [piece, _slot(at.origin.dot(at.basis.x), WALL_LOOP)]
	return piece


## Groups the places of `piece` by the file to draw there: file -> Array[Transform3D].
## `offset` is where the group stands, so that the pattern runs on from a room to the next.
static func split(piece: String, places: Array, offset: Vector3 = Vector3.ZERO) -> Dictionary:
	var by_file: Dictionary = {}
	for i in range(places.size()):
		var at: Transform3D = places[i]
		var file: String = piece_at(piece, at.translated(offset))
		if not by_file.has(file):
			by_file[file] = []
		(by_file[file] as Array).append(at)
	return by_file


## Every file a piece is cut into.
static func files(piece: String) -> Array[String]:
	var out: Array[String] = []
	if piece in GROUNDS:
		for a in range(GROUND_LOOP):
			for b in range(GROUND_LOOP):
				out.append("%s_%d_%d" % [piece, a, b])
	elif piece in WALLS:
		for a in range(WALL_LOOP):
			out.append("%s_%d" % [piece, a])
	else:
		out.append(piece)
	return out


## Pieces are centred on odd metres; the small shift keeps rounding on the right side.
static func _slot(metres: float, loop: int) -> int:
	return posmod(floori(metres / STEP + 0.01), loop)
