class_name CampStage
extends SubViewportContainer
## The party's camp at night, in 3D, behind the game menu: the heroes around
## the fire and a camera that goes to the one whose page is open.

const _Hero := preload("res://scenes/ui/camp/camp_hero.gd")
const _MODELS := "res://assets/voxelgen/%s.glb"

## Camera shots: [position, point looked at, field of view]. They say what the picture
## shows; the long lens takes them from further back and higher (`_place_camera`).
const WIDE := "wide"
const FAR := "far"
const BETWEEN := "between"  ## the whole squad, in the gap between two panels
const BETWEEN_WIDE := "between_wide"  ## the same, beside a wider panel
const COUNTER := "counter"
const _SHOTS := {
	BETWEEN_WIDE: [Vector3(-0.95, 2.3, 9.3), Vector3(-1.05, 0.8, 0), 40.0],
	BETWEEN: [Vector3(0.0, 2.0, 7.6), Vector3(-0.15, 0.85, 0), 40.0],
	FAR: [Vector3(-0.6, 2.6, 8.2), Vector3(-1.5, 1.1, 0), 40.0],
	COUNTER: [Vector3(-0.75, 1.7, -0.75), Vector3(-0.5, 1.25, -3.6), 46.0],
	SPOILS: [Vector3(-0.5, 2.3, -1.3), Vector3(-0.5, 0.55, -3.6), 46.0],
	WIDE: [Vector3(-0.75, 1.3, 5.0), Vector3(-0.95, 0.95, 0), 42.0],
	"warrior": [Vector3(-0.62, 1.4, 2.75), Vector3(-0.44, 1.17, 0), 38.0],
	"mage": [Vector3(1.12, 1.1, 0.42), Vector3(1.1, 0.86, -1.35), 45.0],
	"rogue": [Vector3(2.3, 1.35, 2.35), Vector3(2.32, 1.02, 0.15), 38.0],
}
## Where each hero stays: [position, turn in degrees, seat height, key light].
const _PLACES := {
	"warrior": [Vector3(-1.25, 0, -0.15), 28.0, 0.0, 0.8],
	"mage": [Vector3(0.45, 0, -1.35), -4.0, 0.47, 0.8],
	"rogue": [Vector3(1.6, 0, 0.15), -10.0, 0.0, 3.4],
}
const _SPARE_PLACE := [Vector3(-2.3, 0, 0.5), 40.0, 0.0, 0.8]
const _HEAD_HEIGHT := 2.0
## Props: [model, position, turn in degrees, scale].
const _PROPS := [
	["kit/campfire", Vector3.ZERO, 20.0, 1.0],
	["village/crates", Vector3(-2.7, 0, -1.3), 25.0, 1.0],
	["kit/chest_v2", Vector3(0.45, 0, -1.55), 0.0, 0.75],
	["kit/bedroll", Vector3(2.75, 0, -1.6), 50.0, 1.0],
	["kit/barrel", Vector3(3.3, 0, -0.9), 0.0, 1.0],
]
## Behind the fire, unless someone stands there with their counter.
const _CART := ["village/cart", Vector3(-0.9, 0, -3.3), 14.0, 1.0]
## Who can stand there, by NPC id: [model, position, turn in degrees, scale].
const MERCHANT := "merchant"
const SMITH := "blacksmith"
const WEAVER := "weaver"
## Or what the party found (also the name of its shot).
const SPOILS := "spoils"
const _COUNTERS := {
	MERCHANT: [
		["village/market_stall", Vector3(-0.5, 0, -3.9), 0.0, 1.0],
		["village/keeper_merchant", Vector3(-0.5, 0, -4.4), 0.0, 1.0],
	],
	SPOILS: [
		["kit/chest_open", Vector3(-0.5, 0, -3.6), 0.0, 1.6],
		["village/crates", Vector3(-2.2, 0, -4.3), 25.0, 1.0],
		["kit/barrel", Vector3(1.2, 0, -4.2), 0.0, 1.0],
	],
	WEAVER: [
		["village/tailor_stall", Vector3(-0.5, 0, -3.9), 0.0, 1.0],
		["village/keeper_weaver", Vector3(-0.5, 0, -4.4), 0.0, 1.0],
	],
	SMITH: [
		["village/forge", Vector3(0.1, 0, -4.4), 0.0, 1.0],
		["village/keeper_smith", Vector3(-1.0, 0, -3.5), 12.0, 1.0],
	],
}
const _LANTERN_AT := Vector3(-0.3, 2.1, -2.6)
## From the open chest.
const _GLOW_AT := Vector3(-0.5, 1.0, -3.4)
const _OPENING_TIME := 0.5
const _TREES: Array[Vector2] = [Vector2(-5.2, -3.2), Vector2(-3.4, -5.6), Vector2(-0.4, -7.2),
	Vector2(2.6, -5.6), Vector2(5.0, -4.0), Vector2(6.6, -1.2), Vector2(-7.4, -1.0),
	Vector2(-6.4, -6.4), Vector2(4.6, -7.6), Vector2(1.0, -9.4), Vector2(8.0, -5.0),
	Vector2(-3.0, -9.0)]
const _GROUND_CELLS := 72
const _GROUND_CUBE := 0.25
const _FIRE_ENERGY := 3.6
const _FOG := 0.055
const _SEED := 4
## The camp looks like a model on a table: a long lens (85 mm), tipped down, with blur.
const _LENS_FOV := 13.6
const _DOWN := deg_to_rad(25.0)  ## below the horizon, at least
## Seconds a keeper speaks when their counter opens.
const _WELCOME := 1.6
const _COUNTER_DOWN := deg_to_rad(3.0)  ## from higher the roof of a stall hides its keeper
## What is closer than this share of the shot's distance is not drawn: it was behind the
## camera of the shot, or out of its picture.
const _CLEAR_SHARE := 0.55
const _BLUR := 0.1
## Sharp on each side of the point looked at: a share of its distance in the shot.
const _SHARP_SHARE := 0.32
const _FAR_FADE := 7.0  ## metres
const _NEAR_FADE := 3.0

var _viewport := SubViewport.new()
var _world := Node3D.new()
var _camera := Camera3D.new()
var _fire_light := OmniLight3D.new()
var _key_light := SpotLight3D.new()
var _key_tween: Tween = null
var _sword: Node3D = null
var _cart: Node3D = null
var _heroes: Dictionary = {}  ## character id -> camp hero
var _env := Environment.new()
var _blur := CameraAttributesPractical.new()
## The shot, before the long lens.
var _from: Vector3 = Vector3.ZERO
var _look: Vector3 = Vector3.ZERO
var _fov: float = 40.0
var _down: float = _DOWN
var _clock: float = 0.0
var _flare: float = 0.0
var _camera_tween: Tween = null
var _random := RandomNumberGenerator.new()


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport.own_world_3d = true
	_viewport.handle_input_locally = false
	# With MSAA the depth of field blurs the whole picture.
	_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	add_child(_viewport)
	_viewport.add_child(_world)


func _ready() -> void:
	_random.seed = _SEED
	_add_sky()
	_add_ground()
	for i in range(_PROPS.size()):
		_put(_PROPS[i][0], _PROPS[i][1], _PROPS[i][2], _PROPS[i][3])
	_cart = _put(_CART[0], _CART[1], _CART[2], _CART[3])
	for spot in _TREES:
		_put("village/tree", Vector3(spot.x, 0, spot.y), _random.randf() * 360.0,
			0.85 + _random.randf() * 0.4)
	_add_fire()
	_key_light.light_color = Color("ff9d55")
	_key_light.light_energy = 0.0
	_key_light.spot_range = 6.0
	_key_light.spot_angle = 26.0
	_world.add_child(_key_light)
	_camera.fov = _LENS_FOV
	_blur.dof_blur_far_enabled = true
	_blur.dof_blur_far_transition = _FAR_FADE
	_blur.dof_blur_near_enabled = true
	_blur.dof_blur_near_transition = _NEAR_FADE
	_blur.dof_blur_amount = _BLUR
	_camera.attributes = _blur
	_world.add_child(_camera)
	_camera.current = true
	cut(FAR)


# ---------------------------------------------------------------------------
# Heroes
# ---------------------------------------------------------------------------

## Puts the squad around the fire. Heroes already there keep their place.
## Before a game is started or loaded (main menu), they are the ones it starts with.
func set_squad(squad: Array) -> void:
	for id in _heroes.keys():
		if not id in squad:
			_heroes[id].queue_free()
			_heroes.erase(id)
	_plant_sword("warrior" in squad and GameManager.party == null)
	for i in range(squad.size()):
		var id: String = squad[i]
		var data: CharacterData = GameManager.party.roster.get(id) if GameManager.party \
			else CharacterDatabase.get_character(id)
		if _heroes.has(id) or data == null:
			continue
		var place: Array = _place(id)
		var hero: Node3D = _Hero.new()
		_world.add_child(hero)
		hero.position = place[0]
		hero.rotation_degrees.y = place[1]
		hero.setup(data, float(i), place[2])
		_heroes[id] = hero


## The warrior's sword, in the ground beside them on the main menu: there is no
## backpack yet to tell what they hold.
func _plant_sword(shown: bool) -> void:
	if _sword == null and shown:
		_sword = HeroGear.make_weapon("claymore")
		if _sword == null:
			return
		_sword.position = Vector3(-1.78, 1.0, 0.18)
		_sword.rotation_degrees = Vector3(176, 24, 9)
		_world.add_child(_sword)
	if _sword:
		_sword.visible = shown


static func has_counter(kind: String) -> bool:
	return _COUNTERS.has(kind)


## Puts something behind the fire: MERCHANT, SMITH, WEAVER or SPOILS.
func set_counter(kind: String) -> void:
	if _cart:
		_cart.visible = false
	for prop in _COUNTERS[kind]:
		_open(_put(prop[0], prop[1], prop[2], prop[3]))
	var lantern := OmniLight3D.new()
	lantern.light_color = Color("ffb066")
	lantern.light_energy = 1.6
	lantern.omni_range = 4.0
	lantern.position = _GLOW_AT if kind == SPOILS else _LANTERN_AT
	_world.add_child(lantern)


## Plays the opening of a prop that has one (chest).
func _open(prop: Node3D) -> void:
	var player: AnimationPlayer = prop.get_node_or_null("AnimationPlayer") if prop else null
	if player and player.has_animation("open"):
		player.play("open", -1, player.get_animation("open").length / _OPENING_TIME)


## A short move of the hero: chosen, or given a new item.
func strike(id: String) -> void:
	if _heroes.has(id):
		_heroes[id].strike()


## Where to write a name over the hero's head, in this control's pixels.
func above_head(id: String) -> Vector2:
	var place: Array = _place(id)
	var height: float = _HEAD_HEIGHT - (0.4 if place[2] > 0.0 else 0.0)
	return _camera.unproject_position(place[0] + Vector3(0, height, 0))


func _place(id: String) -> Array:
	return _PLACES.get(id, _SPARE_PLACE)


# ---------------------------------------------------------------------------
# Camera and fire
# ---------------------------------------------------------------------------

## Puts the camera on a shot at once: WIDE, FAR, BETWEEN, BETWEEN_WIDE, COUNTER, SPOILS or a character id.
func cut(shot: String) -> void:
	if _camera_tween:
		_camera_tween.kill()
	var to: Array = _shot(shot)
	_from = to[0]
	_look = to[1]
	_fov = to[2]
	_down = _angle(shot)
	_place_camera(_look)
	_focus(shot)
	_light_hero(shot)


## Moves the camera to a shot, named as for cut().
func go(shot: String, time: float) -> void:
	if _camera_tween:
		_camera_tween.kill()
	if _key_tween:
		_key_tween.kill()
	var to: Array = _shot(shot)
	_focus(shot)
	_camera_tween = create_tween().set_parallel()
	_camera_tween.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_IN_OUT)
	_camera_tween.tween_property(self, "_from", to[0], time)
	_camera_tween.tween_property(self, "_look", to[1], time)
	_camera_tween.tween_property(self, "_fov", to[2], time)
	_camera_tween.tween_property(self, "_down", _angle(shot), time)
	_camera_tween.tween_property(_key_light, "light_energy", 0.0, time * 0.4)
	_camera_tween.tween_callback(_light_hero.bind(shot)).set_delay(time * 0.5)


## Makes the fire jump, from 0 (nothing) to 1.
func flare(strength: float = 1.0) -> void:
	_flare = maxf(_flare, strength)


## How far below the horizon the lens looks.
func _angle(shot: String) -> float:
	if shot == COUNTER:
		return _COUNTER_DOWN
	var to: Array = _shot(shot)
	return maxf(asin((to[0] - to[1]).normalized().y), _DOWN)


func _shot(shot: String) -> Array:
	if _SHOTS.has(shot):
		return _SHOTS[shot]
	var at: Vector3 = _place(shot)[0]
	return [at + Vector3(0.63, 1.4, 2.9), at + Vector3(0.8, 1.17, 0.15), 38.0]


func _focus(shot: String) -> void:
	for id in _heroes:
		_heroes[id].focused = id == shot


## The key light on the hero of a close shot. Seen from the mage's seat, the
## rogue stands in front of the lens: hide them. So does the squad, seen from the counter.
func _light_hero(shot: String) -> void:
	if _key_tween:
		_key_tween.kill()
	for id in _heroes:
		_heroes[id].visible = shot not in [COUNTER, SPOILS] and not (id == "rogue" and shot == "mage")
	if not _heroes.has(shot):
		_key_light.light_energy = 0.0
		return
	var place: Array = _place(shot)
	var chest: Vector3 = Vector3(0, 1.0 if place[2] > 0.0 else 1.25, 0)
	_key_light.look_at_from_position(_shot(shot)[0] + Vector3(1.3, 0.1, 0), place[0] + chest)
	_key_tween = create_tween()
	_key_tween.tween_property(_key_light, "light_energy", place[3], 0.4)


func _process(delta: float) -> void:
	_clock += delta
	_flare = maxf(0.0, _flare - delta * 2.2)
	_fire_light.light_energy = _FIRE_ENERGY + 0.5 * sin(_clock * 9.0) \
		+ 0.35 * sin(_clock * 23.0) + _flare * 3.0
	_fire_light.position.x = 0.03 * sin(_clock * 13.0)
	var sway := Vector3(sin(_clock * 0.5) * 0.02, sin(_clock * 0.7) * 0.015, 0)
	_place_camera(_look + sway)


## The shot through the long lens: from further back, so that what is looked at keeps its
## size, and from higher.
func _place_camera(look: Vector3) -> void:
	var back: Vector3 = _from - _look
	var near_by: float = back.length()
	var distance: float = near_by * tan(deg_to_rad(_fov) / 2.0) / tan(deg_to_rad(_LENS_FOV) / 2.0)
	var level: Vector3 = Vector3(back.x, 0, back.z).normalized()
	var way: Vector3 = level * cos(_down) + Vector3.UP * sin(_down)
	_camera.look_at_from_position(_look + way * distance, look)
	_camera.near = distance - near_by * _CLEAR_SHARE
	_env.fog_density = _FOG * near_by / distance
	var sharp: float = near_by * _SHARP_SHARE
	_blur.dof_blur_far_distance = distance + sharp
	_blur.dof_blur_near_distance = distance - sharp


# ---------------------------------------------------------------------------
# Building the place
# ---------------------------------------------------------------------------

func _add_sky() -> void:
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color("1a2a55")
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("3b4f86")
	_env.ambient_light_energy = 0.32
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_exposure = 1.1
	_env.glow_enabled = true
	_env.glow_intensity = 0.45
	_env.glow_bloom = 0.04
	_env.glow_hdr_threshold = 1.35
	_env.fog_enabled = true
	_env.fog_light_color = Color("15203c")
	_env.fog_sky_affect = 0.0
	var world_env := WorldEnvironment.new()
	world_env.environment = _env
	_world.add_child(world_env)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color("7f9ce8")
	moon.light_energy = 0.55
	moon.rotation_degrees = Vector3(-38, 155, 0)
	_world.add_child(moon)


## Grass cubes, with trodden earth around the fire.
func _add_ground() -> void:
	var material := StandardMaterial3D.new()
	material.roughness = 1.0
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * _GROUND_CUBE
	cube.material = material
	var cubes := MultiMesh.new()
	cubes.transform_format = MultiMesh.TRANSFORM_3D
	cubes.use_colors = true
	cubes.mesh = cube
	cubes.instance_count = _GROUND_CELLS * _GROUND_CELLS
	for i in range(cubes.instance_count):
		@warning_ignore("integer_division")
		var at := Vector3((i / _GROUND_CELLS - 36) * _GROUND_CUBE, 0,
			(i % _GROUND_CELLS - 40) * _GROUND_CUBE)
		var from_fire: float = at.length()
		var bump: float = 0.0 if from_fire < 2.4 else floorf(_random.randf() * 1.35) * 0.05
		at.y = bump - _GROUND_CUBE / 2.0
		cubes.set_instance_transform(i, Transform3D(Basis(), at))
		var earth: bool = from_fire < 1.5 + _random.randf() * 0.9
		var color: Color = Color("5a4330") if earth else Color("3f5a33")
		cubes.set_instance_color(i, color.darkened(_random.randf() * 0.28))
	var ground := MultiMeshInstance3D.new()
	ground.multimesh = cubes
	_world.add_child(ground)


## Null when the model is missing.
func _put(model: String, at: Vector3, turn: float, size: float) -> Node3D:
	var scene: PackedScene = load(_MODELS % model) as PackedScene
	if scene == null:
		push_warning("[CampStage] Missing model: %s" % model)
		return null
	var node: Node3D = scene.instantiate()
	node.position = at
	node.rotation_degrees.y = turn
	node.scale = Vector3.ONE * size
	if model.contains("keeper_"):
		VoxelGenModel.bring_to_life(node)
		FaceMotion.of(node).speak(_WELCOME)
	_world.add_child(node)
	return node


func _add_fire() -> void:
	_fire_light.position = Vector3(0, 0.75, 0.05)
	_fire_light.light_color = Color("ff8b3a")
	_fire_light.omni_range = 7.5
	_fire_light.omni_attenuation = 1.1
	_fire_light.shadow_enabled = true
	_fire_light.shadow_blur = 2.0
	_world.add_child(_fire_light)
	var flames: CPUParticles3D = _make_cubes(46, 0.75, 0.16, 1.45,
		[Color("ffcf70"), Color("ff7a1e"), Color("b3260c")])
	_launch(flames, 0.17, 0.95, 9.0)
	var embers: CPUParticles3D = _make_cubes(26, 3.2, 0.022, 2.2,
		[Color("ffc46b"), Color("ff6a1f"), Color("6a1608")])
	_launch(embers, 0.35, 0.9, 28.0)


## Glowing cubes that shrink and go through `colors` during their life.
func _make_cubes(count: int, life: float, side: float, glow: float,
		colors: Array[Color]) -> CPUParticles3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.albedo_color = Color(glow, glow, glow)
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * side
	cube.material = material
	var cubes := CPUParticles3D.new()
	cubes.mesh = cube
	cubes.amount = count
	cubes.lifetime = life
	cubes.preprocess = life
	cubes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 0.7))
	shrink.add_point(Vector2(0.25, 1))
	shrink.add_point(Vector2(1, 0))
	cubes.scale_amount_curve = shrink
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	ramp.colors = PackedColorArray(colors)
	cubes.color_ramp = ramp
	return cubes


func _launch(cubes: CPUParticles3D, radius: float, speed: float, spread: float) -> void:
	cubes.position.y = 0.22
	cubes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	cubes.emission_sphere_radius = radius
	cubes.direction = Vector3.UP
	cubes.spread = spread
	cubes.gravity = Vector3(0, 0.5, 0)
	cubes.initial_velocity_min = speed * 0.6
	cubes.initial_velocity_max = speed
	cubes.angular_velocity_max = 90.0
	_world.add_child(cubes)
