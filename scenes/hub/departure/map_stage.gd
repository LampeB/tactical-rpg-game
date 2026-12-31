extends SubViewportContainer
## The departure table in 3D: the relief map under a lantern, the party's pawn,
## the pawns of the enemies, and a camera that goes to the chosen place.

const _MapModel := preload("res://scenes/hub/departure/map_model.gd")
const _Hero := preload("res://scenes/ui/camp/camp_hero.gd")

## Part of a road the squad leaves: it stops in front of the enemies.
const _MARCH_STOP := 0.14
const MARCH_TIME := 0.65
const _TRAVEL_TIME := 0.7
const _WIDE_AT := Vector3(-0.3, 9.4, 8.0)
const _WIDE_LOOK := Vector3(-0.3, 0.0, 0.5)
const _CLOSE_FROM := Vector3(0.0, 3.3, 3.9)
const _CLOSE_LOOK := Vector3(0.0, 0.25, 0.0)
const _FOV := 38.0
const _HERO_HEIGHT := 0.62
const _ENEMY_HEIGHT := 0.7
const _ENEMY_SPOTS: Array[Vector3] = [Vector3(0.1, 0, 0.25), Vector3(0.62, 0, 0.0), Vector3(-0.42, 0, 0.05)]
const _IN_TOWN := Vector2(0.1, 0.35)  ## where the party stands in a town, from its centre
const _TRAIL_EVERY := 3
const _TRAIL_SIDE := 0.085
const _TABLE_WOOD := Color("4a2f1c")
const _PAWN_BASE := Color("241710")
const _PLANKS := 9

var _viewport := SubViewport.new()
var _world := Node3D.new()
var _camera := Camera3D.new()
var _lantern := OmniLight3D.new()
var _map: MultiMeshInstance3D = _MapModel.new()
var _party := Node3D.new()
var _enemies := Node3D.new()
var _trail := MultiMeshInstance3D.new()
var _look: Vector3 = _WIDE_LOOK
var _clock: float = 0.0
var _flare: float = 0.0
var _camera_tween: Tween = null
var _trail_tween: Tween = null


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport.own_world_3d = true
	_viewport.handle_input_locally = false
	_viewport.msaa_3d = Viewport.MSAA_2X
	add_child(_viewport)
	_viewport.add_child(_world)


func _ready() -> void:
	_add_light()
	_add_table()
	_map.build(Departures.get_map_places())
	_world.add_child(_map)
	_world.add_child(_party)
	_world.add_child(_enemies)
	_add_trail()
	_camera.fov = _FOV
	_camera.position = _WIDE_AT
	_world.add_child(_camera)
	_camera.current = true


# ---------------------------------------------------------------------------
# Places
# ---------------------------------------------------------------------------

## Shows a place: camera, road and enemies. Null shows the whole map.
func show_place(place: MapLocationData, enemies: Array[EnemyData]) -> void:
	_clear_enemies()
	if _trail_tween:
		_trail_tween.kill()
	if place == null:
		_go(_WIDE_AT, _WIDE_LOOK)
		_trail.multimesh.visible_instance_count = 0
		return
	var at: Vector3 = _get_ground(_MapModel.to_map(place.map_position))
	_go(at + _CLOSE_FROM, at + _CLOSE_LOOK)
	_light_trail(place)
	for i in range(mini(enemies.size(), _ENEMY_SPOTS.size())):
		_add_enemy(enemies[i], at + _ENEMY_SPOTS[i], 0.12 + 0.07 * i)


## Where a place is on the screen, in this control's pixels.
func get_place_on_screen(place: MapLocationData) -> Vector2:
	return _camera.unproject_position(_get_ground(_MapModel.to_map(place.map_position)))


func _get_ground(at: Vector2) -> Vector3:
	return Vector3(at.x, _map.get_height(at), at.y)


func _go(at: Vector3, look: Vector3) -> void:
	if _camera_tween:
		_camera_tween.kill()
	_camera_tween = create_tween().set_parallel()
	_camera_tween.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	_camera_tween.tween_property(_camera, "position", at, _TRAVEL_TIME)
	_camera_tween.tween_property(self, "_look", look, _TRAVEL_TIME)


## Makes the lantern burn brighter for a moment, from 0 (nothing) to 1.
func flare(strength: float = 1.0) -> void:
	_flare = maxf(_flare, strength)


# ---------------------------------------------------------------------------
# Pawns
# ---------------------------------------------------------------------------

## Puts the squad's leader in the town the party is in.
func set_party(leader: CharacterData) -> void:
	for child in _party.get_children():
		child.queue_free()
	# The pawn is sized on the body alone, then takes its items.
	var body: Node3D = CSGCharacterFactory.create_from_character(leader)
	_party.add_child(_make_pawn(body, _HERO_HEIGHT))
	_Hero.show_items(body, leader.id)
	HeroGear.bend_elbows(body)
	_party.position = _get_town_spot(Towns.get_current())
	_party.rotation.y = 0.0


func _get_town_spot(town: MapLocationData) -> Vector3:
	return _get_ground(_MapModel.to_map(town.map_position) + _IN_TOWN)


## The party's pawn vanishes and is in the town.
func teleport(town: TownData) -> void:
	var tween: Tween = create_tween().set_trans(Tween.TRANS_BACK)
	tween.tween_property(_party, "scale", Vector3.ONE * 0.01, MARCH_TIME * 0.4).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		_party.position = _get_town_spot(town)
		flare())
	tween.tween_property(_party, "scale", Vector3.ONE, MARCH_TIME * 0.5).set_ease(Tween.EASE_OUT)


## The party's pawn runs to the place.
func march(place: MapLocationData) -> void:
	if _party.get_child_count() == 0:
		return
	var road: PackedVector2Array = _MapModel.get_route(Towns.get_current(), place)
	var end: float = 1.0 - _MARCH_STOP * _MapModel.ROAD_POINTS / road.size()
	var tween: Tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_method(_put_party_on_road.bind(road), 0.0, end, MARCH_TIME)
	flare()


func _put_party_on_road(done: float, road: PackedVector2Array) -> void:
	var step: float = done * (road.size() - 1)
	var before: Vector2 = road[int(step)]
	var after: Vector2 = road[mini(int(step) + 1, road.size() - 1)]
	_party.position = _get_ground(before.lerp(after, fmod(step, 1.0)))
	_party.position.y += absf(sin(done * PI * 6.0)) * 0.14
	if after != before:
		_party.rotation.y = atan2(after.x - before.x, after.y - before.y)


func _add_enemy(enemy: EnemyData, at: Vector3, delay: float) -> void:
	var pawn: Node3D = _make_pawn(CSGCharacterFactory.create_from_enemy(enemy), _ENEMY_HEIGHT)
	_enemies.add_child(pawn)
	pawn.position = at + Vector3(0, 1.6, 0)
	pawn.rotation.y = 0.35
	pawn.visible = false
	var tween: Tween = pawn.create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(pawn.show)
	tween.tween_property(pawn, "position:y", at.y, 0.35) \
		.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _clear_enemies() -> void:
	for child in _enemies.get_children():
		child.queue_free()


## A model brought to `height`, standing on a base.
func _make_pawn(model: Node3D, height: float) -> Node3D:
	for label in model.find_children("*", "Label3D", true, false):
		(label as Label3D).visible = false
	var pawn := Node3D.new()
	var bounds: AABB = _get_bounds(model)
	# A wolf is longer than it is tall.
	model.scale *= height / maxf(maxf(bounds.size.y, bounds.size.z * 0.8), 0.1)
	model.position.y = 0.05
	pawn.add_child(model)
	var base := MeshInstance3D.new()
	var disc := BoxMesh.new()
	disc.size = Vector3(height * 0.55, 0.05, height * 0.55)
	var material := StandardMaterial3D.new()
	material.albedo_color = _PAWN_BASE
	disc.material = material
	base.mesh = disc
	base.position.y = 0.025
	pawn.add_child(base)
	return pawn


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


# ---------------------------------------------------------------------------
# The glowing road
# ---------------------------------------------------------------------------

func _add_trail() -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = DesignTokens.act_brush * 1.5
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * _TRAIL_SIDE
	cube.material = material
	_trail.multimesh = MultiMesh.new()
	_trail.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_trail.multimesh.mesh = cube
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.add_child(_trail)


func _light_trail(place: MapLocationData) -> void:
	var road: PackedVector2Array = _MapModel.get_route(Towns.get_current(), place)
	var cubes: MultiMesh = _trail.multimesh
	cubes.visible_instance_count = 0
	@warning_ignore("integer_division")
	cubes.instance_count = road.size() / _TRAIL_EVERY
	for i in range(cubes.instance_count):
		var at: Vector3 = _get_ground(road[i * _TRAIL_EVERY]) + Vector3(0, 0.12, 0)
		cubes.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i * 0.7), at))
	_trail_tween = create_tween()
	_trail_tween.tween_property(cubes, "visible_instance_count", cubes.instance_count, 0.5)


# ---------------------------------------------------------------------------
# Light and table
# ---------------------------------------------------------------------------

func _add_light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = DesignTokens.INK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("5b6ea8")
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_hdr_threshold = 1.2
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	_world.add_child(world_env)
	_lantern.light_color = Color("ffb673")
	_lantern.omni_range = 11.0
	_lantern.omni_attenuation = 0.9
	_lantern.shadow_enabled = true
	_lantern.shadow_blur = 1.5
	_world.add_child(_lantern)


func _add_table() -> void:
	var depth: float = 14.0 / _PLANKS
	for i in range(_PLANKS):
		var plank := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(24.0, 0.3, depth - 0.05)
		var material := StandardMaterial3D.new()
		material.albedo_color = _TABLE_WOOD.darkened(0.12 * (i % 3))
		material.roughness = 0.8
		box.material = material
		plank.mesh = box
		plank.position = Vector3(0, -0.62, (i - (_PLANKS - 1) / 2.0) * depth)
		_world.add_child(plank)


func _process(delta: float) -> void:
	_clock += delta
	_flare = maxf(0.0, _flare - delta * 2.2)
	_lantern.light_energy = 3.4 + 0.12 * sin(_clock * 7.0) + 0.08 * sin(_clock * 17.0) + _flare * 1.6
	_lantern.position = Vector3(_look.x * 0.75 + 0.9, 3.6, _look.z * 0.75 + 0.3)
	var sway := Vector3(sin(_clock * 0.5) * 0.02, 0, sin(_clock * 0.7) * 0.02)
	_camera.look_at_from_position(_camera.position, _look + sway)
