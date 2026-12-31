class_name GreatTreeLeaves
extends MultiMeshInstance3D
## The foliage of the great tree: about sixteen thousand separate leaves, small boxes on the
## 6 cm grid of the tree, so the sky and the sun come through between them.
## One MultiMesh: a single draw call per pass. Built once, always the same.

## Where a spray of leaves hangs, at the ends of the twigs of `great_tree.glb`
## (printed by VoxelGen: `library/dressing.py`, `print_sprays`).
const SPRAYS: Array[Vector3] = [
	Vector3(3.1, 5.9, 2.2), Vector3(2.3, 6.3, 2.7), Vector3(2.6, 7.3, 1.3), Vector3(3.4, 7.3, 2.9),
	Vector3(1.6, 6.3, 1.8), Vector3(3.5, 5.8, 1.2), Vector3(2.4, 5.3, 3.5), Vector3(2.3, 5.9, 0.7),
	Vector3(4.0, 5.7, 3.1), Vector3(1.3, 5.2, 3.1), Vector3(-0.7, 7.1, 3.6), Vector3(-1.5, 6.7, 4.3),
	Vector3(-1.0, 7.9, 2.8), Vector3(-0.3, 6.3, 4.4), Vector3(-2.2, 6.0, 3.4), Vector3(-0.0, 7.1, 3.0),
	Vector3(-1.2, 7.6, 5.1), Vector3(-1.7, 5.9, 2.3), Vector3(0.4, 7.7, 4.4), Vector3(-2.5, 6.5, 4.6),
	Vector3(-3.1, 6.5, 0.7), Vector3(-4.0, 6.7, 1.0), Vector3(-3.4, 6.1, -0.2), Vector3(-2.7, 5.9, 1.4),
	Vector3(-4.6, 5.7, 0.4), Vector3(-2.3, 7.5, -0.0), Vector3(-3.5, 6.8, 2.1), Vector3(-3.7, 5.6, -0.8),
	Vector3(-2.0, 7.1, 1.3), Vector3(-4.8, 7.4, 1.6), Vector3(-0.7, 5.7, -3.7), Vector3(-1.5, 7.4, -3.3),
	Vector3(-1.2, 7.7, -4.6), Vector3(-0.3, 6.0, -3.1), Vector3(-2.2, 5.8, -4.0), Vector3(0.1, 5.7, -4.2),
	Vector3(-1.1, 7.2, -2.4), Vector3(-1.9, 6.2, -5.0), Vector3(0.5, 6.2, -3.6), Vector3(-2.5, 7.8, -2.8),
	Vector3(3.6, 7.2, -2.2), Vector3(2.6, 7.1, -1.8), Vector3(3.3, 7.4, -3.0), Vector3(3.8, 7.2, -1.3),
	Vector3(2.0, 6.2, -2.3), Vector3(4.1, 7.4, -3.1), Vector3(2.7, 5.8, -0.8), Vector3(2.4, 6.8, -3.4),
	Vector3(4.5, 7.0, -1.2), Vector3(1.6, 7.5, -1.7), Vector3(-0.4, 10.6, 2.3), Vector3(-1.3, 8.6, 2.7),
	Vector3(-0.5, 10.1, 1.4), Vector3(-0.3, 8.9, 3.1), Vector3(-1.9, 8.9, 2.1), Vector3(0.2, 9.5, 1.3),
	Vector3(-0.7, 9.1, 3.6), Vector3(-1.5, 9.9, 0.9), Vector3(0.6, 8.7, 3.1), Vector3(-2.1, 10.4, 3.2),
	Vector3(-1.8, 10.2, -1.3), Vector3(-2.8, 10.8, -0.9), Vector3(-2.1, 10.1, -2.1), Vector3(-1.4, 9.3, -0.6),
	Vector3(-3.4, 10.5, -1.1), Vector3(-1.1, 9.8, -1.8), Vector3(-2.3, 9.6, 0.1), Vector3(-2.8, 9.3, -2.7),
	Vector3(-0.9, 8.5, -0.4), Vector3(-3.9, 9.4, -0.8), Vector3(1.3, 9.8, -2.3), Vector3(0.5, 10.5, -1.7),
	Vector3(0.8, 9.4, -3.1), Vector3(1.4, 9.9, -1.4), Vector3(-0.3, 11.1, -2.4), Vector3(2.1, 11.5, -2.7),
	Vector3(0.9, 10.0, -0.9), Vector3(0.1, 10.1, -3.6), Vector3(2.3, 11.0, -1.4), Vector3(-0.5, 10.8, -1.2),
	Vector3(2.6, 10.3, 1.1), Vector3(1.6, 8.8, 1.4), Vector3(2.2, 8.6, 0.2), Vector3(2.7, 10.3, 1.9),
	Vector3(1.0, 10.0, 1.1), Vector3(3.3, 9.4, 0.4), Vector3(2.0, 8.5, 2.5), Vector3(1.5, 9.5, -0.3),
	Vector3(3.8, 8.6, 1.2), Vector3(0.9, 9.8, 2.1), Vector3(0.3, 11.7, -0.2), Vector3(-0.5, 11.4, 0.3),
	Vector3(-0.2, 11.2, -1.1), Vector3(0.3, 11.6, 0.8), Vector3(-1.2, 11.7, -0.5), Vector3(1.0, 11.6, -0.9),
	Vector3(-0.5, 9.9, 1.1), Vector3(-0.5, 10.9, -1.7), Vector3(1.4, 10.1, 0.4), Vector3(-1.7, 9.7, 0.4),
]
const LEAVES_PER_SPRAY := 210
## Holes through the whole crown: no leaf where the noise is under this.
const HOLES := -0.2
const HOLES_FREQUENCY := 0.7
## Side of a voxel of the tree, in metres.
const VOXEL := 0.0625
## Sizes of a leaf, in voxels.
const SIZES: Array[Vector3] = [Vector3(3, 1, 2), Vector3(2, 1, 3), Vector3(2, 1, 2), Vector3(2, 1, 1), Vector3(1, 1, 2), Vector3(1, 2, 2)]
## From the shade of the crown to the leaves in the sun.
const TONES: Array[Color] = [Color("2f5226"), Color("3f6b2b"), Color("55852f"), Color("74a03a"), Color("98b94c")]
## The sun of `hub.gd` (`SUN_ANGLES`): how far a ray moves (x, z) for one metre of height.
const SUN_SLANT := Vector2(0.481, -0.616)
## Leaves in the air at once.
const FALLING := 45
## How far the wind may carry a leaf out of the still crown, in metres.
const WIND_REACH := 0.6
## Lowest leaves, above the follow camera.
const LOWEST := 4.9
const HIGHEST := 12.5

const _SHADER: Shader = preload("res://assets/shaders/tree_leaves.gdshader")


func _init() -> void:
	name = "GreatTreeLeaves"
	var box := BoxMesh.new()
	box.size = Vector3.ONE * VOXEL
	box.material = _material()
	var tones := PackedColorArray()
	var places: Array[Transform3D] = grow(tones)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = box
	multimesh.instance_count = places.size()
	for i in range(places.size()):
		multimesh.set_instance_transform(i, places[i])
		# a shader reads the colour as it is: linear
		multimesh.set_instance_color(i, tones[i].srgb_to_linear())
	extra_cull_margin = WIND_REACH
	add_child(_falling())


## Where each leaf is (its scale is its size in voxels); fills `tones` with their colours.
static func grow(tones: PackedColorArray) -> Array[Transform3D]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var holes := FastNoiseLite.new()
	holes.seed = 11
	holes.frequency = HOLES_FREQUENCY
	var places: Array[Transform3D] = []
	for spray in SPRAYS:
		var radius: float = rng.randf_range(0.8, 1.25)
		var tilt := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 0.45)
		var tone: float = rng.randf_range(-0.5, 0.5)
		for k in range(LEAVES_PER_SPRAY):
			# a thin pad that droops at its edge, denser in the middle
			var flat := Vector2.from_angle(rng.randf() * TAU) * radius * pow(rng.randf(), 0.6)
			var drop: float = 0.35 * flat.length_squared() / radius
			var at := spray + Vector3(flat.x, flat.dot(tilt) - drop + rng.randfn(0.0, 0.13), flat.y)
			at.y = maxf(at.y, LOWEST)
			# along the sun's rays, so that a hole goes right through
			if holes.get_noise_2d(at.x - at.y * SUN_SLANT.x, at.z - at.y * SUN_SLANT.y) < HOLES:
				continue
			var size: Vector3 = SIZES[rng.randi() % SIZES.size()]
			# a few millimetres apart in height: two leaves that cross would flicker
			var nudge := Vector3(0.0, (places.size() % 8) * 0.003, 0.0)
			places.append(Transform3D(Basis.from_scale(size), at.snappedf(VOXEL) + nudge))
			var high: float = (at.y - LOWEST) / (HIGHEST - LOWEST)
			var shade: int = clampi(roundi(high * 2.4 + 0.8 + tone + rng.randf_range(-0.9, 0.9)), 0, TONES.size() - 1)
			tones.append(TONES[shade])
	return places


## The wind, and the light that goes through a leaf: from below it is pale green, not black.
static func _material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _SHADER
	return mat


## A few leaves let go and drift down over the terrace.
static func _falling() -> CPUParticles3D:
	var leaf := BoxMesh.new()
	leaf.size = Vector3(0.07, 0.025, 0.07)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	leaf.material = mat
	var greens := Gradient.new()
	greens.set_color(0, TONES[2])
	greens.set_color(1, TONES[4])
	var falling := CPUParticles3D.new()
	falling.name = "FallingLeaves"
	falling.mesh = leaf
	falling.amount = FALLING
	falling.lifetime = 8.0
	falling.preprocess = 8.0
	falling.position.y = 6.0
	falling.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	falling.emission_box_extents = Vector3(3.6, 0.8, 3.6)
	falling.direction = Vector3(1.0, -0.6, 0.3)
	falling.spread = 40.0
	falling.gravity = Vector3(0.12, -0.12, 0.05)
	falling.initial_velocity_min = 0.4
	falling.initial_velocity_max = 1.0
	falling.angular_velocity_min = -160.0
	falling.angular_velocity_max = 160.0
	falling.color_initial_ramp = greens
	return falling
