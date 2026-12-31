class_name BattleLens
extends Camera3D
## The long lens a dungeon fight is seen through (85 mm, blur, tipped down): the fight
## looks like a model on a table. `source` is the camera that BattleCameraDirector and
## AttackCinematic move; it is not drawn. Each frame the lens takes its shot, steps back
## along its view until the fighters in the middle keep their size, and tips around them.
## See docs/combat-system.md, "The long lens".

## The lens stands where this frame is drawn from.
signal placed(at: Vector3)

const FOCAL_MM := 85.0
const TILT := deg_to_rad(15.0)
## The view stays between these, in radians below the horizon: lower, the lens would go
## under the floor as it steps back; higher, only the top of the heads would show.
const LOWEST := deg_to_rad(8.0)
const HIGHEST := deg_to_rad(70.0)
const BLUR := 0.1
## After the nodes that move the source (its tweens show one frame later); what is placed on
## the picture comes later still.
const PROCESS_ORDER := 100

const _HALF_FILM_MM := 10.125  ## a 16:9 picture on a 36 mm wide film
const _CUT := 2.0  ## metres: a source that moves more in one frame has cut to another shot
const _FOCUS_SPEED := 7.0
const _NEAREST_FOCUS := 0.8  ## metres
const _FIGHTER_MIDDLE := 1.0  ## metres above their feet
## How fast a fighter counts less for the focus away from the middle of the picture.
const _FOCUS_NARROWNESS := 3.0
## Metres sharp on each side of the focus: a share of its distance from the source.
const _SHARP_SHARE := 0.4
const _SHARP := Vector2(0.8, 6.0)  ## least, most
const _FAR_FADE := Vector2(2.5, 7.0)  ## least, most
const _NEAR_FADE := 3.0
## Between these distances of the focus from the source, a shot becomes one of the whole
## battlefield: every fighter is sharp (one of them may be the target), seen from a bit
## further so that the tilt pushes nobody under the turn order.
const _WIDE := Vector2(7.0, 10.0)
const _WIDE_STEP_BACK := 0.12

var _source: Camera3D = null
var _get_fighters: Callable
var _focus: float = 0.0  ## metres from the source, along its view
var _seen_from: Vector3 = Vector3.ZERO  ## where the source was in the last frame
var _share: float = 0.0  ## from the source's own lens (0) to the long one (1)
var _blend_time: float = 0.0
var _blur := CameraAttributesPractical.new()


func _init() -> void:
	process_priority = PROCESS_ORDER
	_blur.dof_blur_far_enabled = true
	_blur.dof_blur_near_enabled = true
	_blur.dof_blur_near_transition = _NEAR_FADE
	attributes = _blur


## Takes over from `source`, whose lens turns into the long one in `blend_time` seconds.
## `get_fighters` returns the models (Array[Node3D]) to focus on.
func start(source: Camera3D, get_fighters: Callable, blend_time: float) -> void:
	_source = source
	_get_fighters = get_fighters
	_blend_time = blend_time
	var fighters: Array[Node3D] = _get_fighters.call()
	_focus = _find_focus(fighters)
	near = source.near
	far = source.far
	_place(fighters)
	make_current()


## Gives the picture back to the source, at once or (after a victory) once the loot screen
## hides the change. Until then the last picture stays.
func finish(is_behind_loot_screen: bool) -> void:
	set_process(false)
	if is_behind_loot_screen:
		EventBus.loot_screen_shown.connect(_give_back, CONNECT_ONE_SHOT)
	else:
		_give_back()


func _give_back() -> void:
	if is_instance_valid(_source) and _source.is_inside_tree():
		_source.make_current()
	queue_free()


func _process(delta: float) -> void:
	if not is_instance_valid(_source) or not _get_fighters.is_valid():
		_give_back()
		return
	_share = 1.0 if _blend_time <= 0.0 else minf(_share + delta / _blend_time, 1.0)
	var fighters: Array[Node3D] = _get_fighters.call()
	var is_cut: bool = _source.global_position.distance_to(_seen_from) > _CUT
	_focus = lerpf(_focus, _find_focus(fighters),
		1.0 if is_cut else 1.0 - exp(-_FOCUS_SPEED * delta))
	_place(fighters)


func _place(fighters: Array[Node3D]) -> void:
	_seen_from = _source.global_position
	var share: float = smoothstep(0.0, 1.0, _share)
	var zoom: float = tan(deg_to_rad(_source.fov) / 2.0)
	# in proportions, so that the steps back look even
	var new_zoom: float = zoom * pow(_HALF_FILM_MM / FOCAL_MM / zoom, share)
	var wide: float = smoothstep(_WIDE.x, _WIDE.y, _focus) * share
	var distance: float = _focus * zoom / new_zoom * (1.0 + _WIDE_STEP_BACK * wide)
	fov = rad_to_deg(2.0 * atan(new_zoom))
	h_offset = _source.h_offset
	v_offset = _source.v_offset
	global_transform = get_pose(_source.global_transform.orthonormalized(), _focus, distance,
		share)
	var sharp: float = clampf(_focus * _SHARP_SHARE, _SHARP.x, _SHARP.y)
	var last: float = maxf(sharp, _find_last_depth(fighters) - distance + _SHARP.x)
	_blur.dof_blur_far_distance = distance + lerpf(sharp, last, wide)
	_blur.dof_blur_far_transition = clampf(_focus, _FAR_FADE.x, _FAR_FADE.y)
	_blur.dof_blur_near_distance = maxf(distance - sharp, near)
	_blur.dof_blur_amount = BLUR * share
	placed.emit(global_position)


## The shot `from`, taken `distance` away from its point at `focus` metres and tipped down
## around that point (`share` of the way, 0 to 1).
static func get_pose(from: Transform3D, focus: float, distance: float, share: float) -> Transform3D:
	var down: float = asin(clampf(from.basis.z.y, -1.0, 1.0))
	var wanted: float = clampf(down + TILT, LOWEST, maxf(HIGHEST, down))
	var view: Basis = Basis(from.basis.x, -(wanted - down) * share) * from.basis
	var pivot: Vector3 = from.origin - from.basis.z * focus
	return Transform3D(view, pivot + view.z * distance)


## Distance of the furthest fighter from the lens, along its view.
func _find_last_depth(fighters: Array[Node3D]) -> float:
	var last: float = 0.0
	for fighter in fighters:
		if is_instance_valid(fighter):
			last = maxf(last, -(fighter.global_position * global_transform).z)
	return last


## Distance of the fighters nearest to the middle of the source's picture. Stays as it is
## when nobody is in front of it.
func _find_focus(fighters: Array[Node3D]) -> float:
	var from: Transform3D = _source.global_transform.orthonormalized()
	var zoom: float = tan(deg_to_rad(_source.fov) / 2.0)
	var sum: float = 0.0
	var weights: float = 0.0
	for fighter in fighters:
		if not is_instance_valid(fighter) or not fighter.is_visible_in_tree():
			continue
		var at: Vector3 = (fighter.global_position + Vector3.UP * _FIGHTER_MIDDLE) * from
		var depth: float = -at.z
		if depth < _NEAREST_FOCUS:
			continue
		var from_middle: float = Vector2(at.x, at.y).length() / (depth * zoom)
		var weight: float = exp(-_FOCUS_NARROWNESS * from_middle * from_middle) / depth
		sum += depth * weight
		weights += weight
	if is_zero_approx(weights):
		return maxf(_focus, _NEAREST_FOCUS)
	return sum / weights
