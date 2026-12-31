extends "res://scenes/hub/hub.gd"
## Tarvil, the second town: a fishing village on an island. The square of the
## first town with lower houses, and a quay on the sea instead of its south side.
## See docs/hub-and-missions.md, "Towns".

## The quay: from the square to this z, between two side walls.
const QUAY_EDGE := 16.0
const QUAY_HALF := 18.0
## Low, so that the follow camera sees over it.
const SEA_WALL_HEIGHT := 1.0
const SEA_LEVEL := -0.35
const SEA_SIZE := Vector2(600.0, 300.0)
const SEA_COLOR := Color("3f78a8")
## The shore goes on behind the houses, from this z.
const SHORE_FROM := 8.0
const HOUSE_SEED := 100
## The waves are heard all along the quay.
const SEA_SOUNDS_AT: Array[Vector3] = [Vector3(-12.0, 0.0, 19.0), Vector3(12.0, 0.0, 19.0)]

const TARVIL_STATIONS: Array = [
	{"id": "departure", "label": "Departure table", "asset": "map_table",
		"pos": Vector3(10.0, 0.0, -6.0), "yaw": -PI / 2.0, "box": Vector3(2.3, 1.0, 1.45)},
	{"id": "merchant", "label": "Merchant", "asset": "market_stall",
		"pos": Vector3(-7.0, 0.0, 12.8), "yaw": PI, "box": Vector3(2.5, 1.0, 1.3),
		"keeper": "keeper_merchant"},
	{"id": "doctor", "label": "Doctor (heal the party)", "asset": "herb_stall",
		"pos": Vector3(7.0, 0.0, 12.8), "yaw": PI, "box": Vector3(2.5, 1.0, 1.3),
		"keeper": "keeper_doctor"},
	{"id": "party", "label": "Party camp", "asset": "campfire",
		"pos": Vector3(5.0, 0.0, 3.0), "yaw": 0.0, "box": Vector3(1.2, 0.5, 1.2)},
]

const TARVIL_SCENERY: Array = [
	{"asset": "well", "pos": Vector3(-5.0, 0.0, -3.0), "yaw": 0.0, "box": Vector3(1.8, 1.0, 1.8)},
	{"asset": "signpost", "pos": Vector3(3.0, 0.0, -10.5), "yaw": 0.0, "box": Vector3(0.6, 2.4, 0.6)},
	{"asset": "tree", "pos": Vector3(-8.0, 0.0, 3.5), "yaw": 0.6, "box": Vector3(0.7, 3.0, 0.7)},
	# the quay
	{"asset": "crates", "pos": Vector3(-12.0, 0.0, 15.0), "yaw": 0.2, "box": Vector3(1.8, 1.3, 1.2)},
	{"asset": "barrel", "pos": Vector3(-10.4, 0.0, 15.3), "yaw": 0.0, "box": Vector3(0.6, 0.9, 0.6)},
	{"asset": "barrel", "pos": Vector3(-3.5, 0.0, 15.4), "yaw": 0.0, "box": Vector3(0.6, 0.9, 0.6)},
	{"asset": "crates", "pos": Vector3(4.0, 0.0, 15.2), "yaw": 3.0, "box": Vector3(1.8, 1.3, 1.2)},
	{"asset": "barrel", "pos": Vector3(11.5, 0.0, 15.3), "yaw": 0.0, "box": Vector3(0.6, 0.9, 0.6)},
	{"asset": "cart", "pos": Vector3(-17.0, 0.0, 14.0), "yaw": PI / 2.0, "box": Vector3(3.0, 1.4, 1.6)},
	{"asset": "cart", "pos": Vector3(17.0, 0.0, 14.0), "yaw": PI / 2.0, "box": Vector3(3.0, 1.4, 1.6)},
	# street blockers
	{"asset": "cart", "pos": Vector3(0.0, 0.0, -21.5), "yaw": 0.15, "box": Vector3(3.0, 1.4, 1.6)},
	{"asset": "crates", "pos": Vector3(21.5, 0.0, 0.0), "yaw": PI / 2.0, "box": Vector3(1.8, 1.3, 1.2)},
	{"asset": "cart", "pos": Vector3(-21.5, 0.0, 0.0), "yaw": PI / 2.0 + 0.1, "box": Vector3(3.0, 1.4, 1.6)},
]


func _get_town_id() -> String:
	return "tarvil"


## At the end of the north street, facing the square and the sea.
func _get_spawn() -> Vector3:
	return Vector3(0.0, 0.0, -13.0)


func _get_spawn_yaw() -> float:
	return PI


func _get_stations() -> Array:
	return TARVIL_STATIONS


func _get_scenery() -> Array:
	return TARVIL_SCENERY


## The houses of the first town without the south side, those of the square with
## one storey.
func _get_house_specs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for spec in house_specs():
		var at: Vector3 = spec["pos"]
		if at.z > PLAZA_HALF:
			continue
		if spec["door"]:
			spec["floors"] = 1
		spec["seed"] = int(spec["seed"]) + HOUSE_SEED
		out.append(spec)
	return out


func _get_streets() -> Array[Vector3]:
	return [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD]


func _get_ground_kind(x: float, z: float) -> String:
	if z > QUAY_EDGE:
		return ""
	if z > PLAZA_HALF or (z > SHORE_FROM and absf(x) > QUAY_HALF):
		return "cobble_tile"
	return ground_kind(x, z)


func _build_village() -> void:
	super()
	_add_box(Vector3(0.0, SEA_WALL_HEIGHT / 2.0, QUAY_EDGE),
		Vector3(QUAY_HALF * 2.0, SEA_WALL_HEIGHT, 0.5), 0.0)
	var depth: float = QUAY_EDGE - PLAZA_HALF
	for side in [-1.0, 1.0]:
		_add_box(Vector3(side * QUAY_HALF, 2.0, PLAZA_HALF + depth / 2.0), Vector3(0.5, 4.0, depth), 0.0)
	_add_sea()


func _add_sounds() -> void:
	for at in SEA_SOUNDS_AT:
		_add_sound("sea", at)


func _get_surroundings() -> String:
	return "harbour"


func _add_sea() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = SEA_COLOR
	material.roughness = 0.25
	var plane := PlaneMesh.new()
	plane.size = SEA_SIZE
	plane.material = material
	var sea := MeshInstance3D.new()
	sea.name = "Sea"
	sea.mesh = plane
	sea.position = Vector3(0.0, SEA_LEVEL, SHORE_FROM + SEA_SIZE.y / 2.0)
	add_child(sea)
