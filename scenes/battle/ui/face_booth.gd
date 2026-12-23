class_name FaceBooth
extends Node
## Takes the portraits of the fighters from their own 3D models: the head of who has
## one, the top of the others. One small picture per model, drawn once.

const _SIDE := 144
const _HEAD_ROOM := 1.5  ## how much wider than the head the picture is
const _BUST := 0.5  ## share of a body without a head of its own
const _TURN := 24.0  ## degrees, three-quarter view

var _faces: Dictionary = {}  ## model id -> ViewportTexture


func get_face(entity: CombatEntity) -> Texture2D:
	var id: String = _id_of(entity)
	if id.is_empty():
		return null
	if not _faces.has(id):
		_faces[id] = _take(entity)
	return _faces[id]


func _id_of(entity: CombatEntity) -> String:
	if entity.is_player:
		return entity.character_data.id if entity.character_data else ""
	return entity.enemy_data.id if entity.enemy_data else ""


func _take(entity: CombatEntity) -> Texture2D:
	var booth := SubViewport.new()
	booth.size = Vector2i(_SIDE, _SIDE)
	booth.own_world_3d = true
	booth.transparent_bg = true
	booth.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(booth)
	var model: Node3D = CSGCharacterFactory.create_from_character(entity.character_data) \
		if entity.is_player else CSGCharacterFactory.create_from_enemy(entity.enemy_data)
	for label in model.find_children("*", "Label3D", true, false):
		(label as Label3D).visible = false
	booth.add_child(model)
	_aim(booth, model)
	_light(booth)
	return booth.get_texture()


func _aim(booth: SubViewport, model: Node3D) -> void:
	var head: Node3D = model.find_child("Head", true, false) as Node3D
	var box: AABB = _bounds(head if head else model)
	var side: float = maxf(box.size.x, box.size.y) * _HEAD_ROOM
	var middle: Vector3 = box.get_center()
	if head == null:
		side = maxf(box.size.x, box.size.y * _BUST)
		middle.y = box.end.y - side * 0.45
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(0.1, side)
	booth.add_child(camera)
	var away := Vector3(0, 0.12, 1.0).rotated(Vector3.UP, deg_to_rad(_TURN))
	camera.look_at_from_position(middle + away * 5.0, middle)
	camera.current = true


func _bounds(part: Node3D) -> AABB:
	var box := AABB(part.global_position, Vector3.ZERO)
	var is_first: bool = true
	var shapes: Array[Node] = part.find_children("*", "VisualInstance3D", true, false)
	if part is VisualInstance3D:
		shapes.append(part)
	for shape in shapes:
		var visual: VisualInstance3D = shape as VisualInstance3D
		if visual is Light3D or visual is Label3D:
			continue
		var one: AABB = visual.global_transform * visual.get_aabb()
		box = one if is_first else box.merge(one)
		is_first = false
	return box


func _light(booth: SubViewport) -> void:
	var sky := Environment.new()
	sky.background_mode = Environment.BG_CLEAR_COLOR
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = DesignTokens.FLAME_PALE
	sky.ambient_light_energy = 0.55
	var world := WorldEnvironment.new()
	world.environment = sky
	booth.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.1
	sun.rotation_degrees = Vector3(-35, 60, 0)
	booth.add_child(sun)
