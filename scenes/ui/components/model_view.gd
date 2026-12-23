extends SubViewportContainer
## Shows one 3D model, lit and framed, inside an interface.

const FOV := 28.0
const VIEW_DIRECTION := Vector3(0.75, 0.35, 0.85)
const DISTANCE_PER_RADIUS := 3.7
const LIGHT_COLOR := Color("ffe9cc")

var _viewport: SubViewport
var _camera: Camera3D
var _model: Node3D = null


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	add_child(_viewport)
	var environment := WorldEnvironment.new()
	environment.environment = _make_environment()
	_viewport.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, 40, 0)
	light.light_energy = 1.1
	_viewport.add_child(light)
	_camera = Camera3D.new()
	_camera.fov = FOV
	_viewport.add_child(_camera)


func _make_environment() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = DesignTokens.INSET
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = LIGHT_COLOR
	env.ambient_light_energy = 0.55
	return env


## Replaces the model shown and takes ownership of `model`. Null shows nothing.
func show_model(model: Node3D) -> void:
	if _model:
		_model.queue_free()
	_model = model
	if model == null:
		return
	# The battle factories add a floating name above the head.
	for label in model.find_children("*", "Label3D", true, false):
		(label as Label3D).visible = false
	_viewport.add_child(model)
	var bounds: AABB = _get_bounds(model)
	var center: Vector3 = bounds.get_center()
	var distance: float = maxf(bounds.size.length() * 0.5, 0.1) * DISTANCE_PER_RADIUS
	_camera.position = center + VIEW_DIRECTION.normalized() * distance
	_camera.basis = Basis.looking_at(center - _camera.position)


func _get_bounds(model: Node3D) -> AABB:
	var bounds := AABB()
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		var to_model: Transform3D = Transform3D.IDENTITY
		var current: Node3D = mesh
		while current:
			to_model = current.transform * to_model
			current = null if current == model else current.get_parent() as Node3D
		var box: AABB = to_model * mesh.get_aabb()
		bounds = box if bounds.size == Vector3.ZERO else bounds.merge(box)
	return bounds
