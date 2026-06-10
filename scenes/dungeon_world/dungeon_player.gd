extends CharacterBody3D
## Party leader representation in the 3D dungeon world.
## WASD movement mapped to isometric screen directions (camera Y = 45°).
## Placeholder visuals; replaced with final model in a later milestone.

const SPEED    := 6.0
const GRAVITY  := 20.0
const CAP_H    := 1.8   # capsule total height
const CAP_R    := 0.3   # capsule radius


func _ready() -> void:
	_build_collision()
	_build_visuals()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	var raw := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_down")  - Input.get_action_strength("move_up")
	)
	if raw.length_squared() > 0.0:
		raw = raw.normalized()

	# Isometric movement: camera looks from the +X+Z corner at 45° Y rotation.
	# Screen "up"    → world (-1, 0, -1) normalized
	# Screen "right" → world (+1, 0, -1) normalized
	var fwd := Vector3(-1.0, 0.0, -1.0).normalized()
	var rgt := Vector3( 1.0, 0.0, -1.0).normalized()
	var dir := fwd * (-raw.y) + rgt * raw.x
	if dir.length_squared() > 0.0:
		dir = dir.normalized()

	velocity.x = dir.x * SPEED
	velocity.z = dir.z * SPEED
	move_and_slide()


# --- setup ---

func _build_collision() -> void:
	var shape := CapsuleShape3D.new()
	shape.height = CAP_H
	shape.radius = CAP_R
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0.0, CAP_H / 2.0, 0.0)
	add_child(col)


func _build_visuals() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.75, 0.20)  # bright gold — easy to spot
	var mesh := CapsuleMesh.new()
	mesh.height = CAP_H
	mesh.radius = CAP_R
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = Vector3(0.0, CAP_H / 2.0, 0.0)
	add_child(inst)
