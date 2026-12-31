extends DirectionalLight3D
## A light behind the bodies, as seen from the camera: it draws a warm edge around the
## heroes and the monsters, so they stand out in the dark rooms of a dungeon. It lights
## nothing else (VoxelSurfaces.BODY_LAYER) and casts no shadow.

const COLOR := Color(1.0, 0.72, 0.42)
const ENERGY := 3.5
## How far to the side of the view the light stands, and how high: straight behind, it
## would light nothing that the camera sees.
const SIDE_DEGREES := -62.0
const HEIGHT := 0.7


func _init() -> void:
	name = "BodyRimLight"
	light_color = COLOR
	light_energy = ENERGY
	light_specular = 0.3
	light_cull_mask = VoxelSurfaces.BODY_LAYER
	sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	process_priority = BattleLens.PROCESS_ORDER + 1  # after what moves the camera


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		follow(camera.global_basis)


## Places the light for a camera turned that way; only its heading counts.
func follow(camera_basis: Basis) -> void:
	var ahead: Vector3 = Vector3.UP.cross(camera_basis.x).normalized()
	if ahead.is_zero_approx():
		return
	var from: Vector3 = ahead.rotated(Vector3.UP, deg_to_rad(SIDE_DEGREES)) + Vector3.UP * HEIGHT
	global_basis = Basis.looking_at(-from)
