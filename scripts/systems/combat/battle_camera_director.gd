class_name BattleCameraDirector
extends Node
## Moves a combat camera between the presets of a BattleCameraConfig in answer
## to CombatOrchestrator signals: menu shots around the hero who plays, wide shot
## for the target choice, action shots, shake. Shared by the classic battle scene and the dungeon combat bridge.
## Positions are world space: arena_center and the models' global positions.

const _CLEAR_SIGHT := 0.8  ## metres kept between a fighter and the line from the lens to the hero
const _CLOSEST := 0.2  ## metres
const _IN_VIEW := PI / 4.0  ## beyond this from the middle of the lens, the hero is out of the picture
## Share of a menu shot's angle tried in turn until nobody hides the hero.
const _ANGLES: Array[float] = [1.0, 0.5, 0.0, -0.5, -1.0]

## The camera this director moves.
var camera: Camera3D = null
## BattleCameraConfig (presets + action sequence settings). Null = no camera moves.
var config: Resource = null
## World-space arena centre and arena rotation (same values as the orchestrator).
var arena_center: Vector3 = Vector3.ZERO
var arena_rotation_y: float = 0.0

var _orchestrator: Node = null
var _tween: Tween = null
var _shake_tween: Tween = null
var _home_pos: Vector3 = Vector3.ZERO
var _home_look: Vector3 = Vector3.ZERO
var _menu_preset: Resource = null  ## Preset the menu camera rests on (player_turn or the chosen category)
var _last_shot: Array = []  ## What the camera shows or moves to (skip re-applying the same shot)
var _is_list_open: bool = false  ## The weapons, spells or items are listed
var _hover_action: int = -1  ## Top-level action currently hovered (-1 = none)
var _target_select: bool = false  ## Target selection is on screen


# =============================================================
# Setup
# =============================================================

func bind(orchestrator: Node) -> void:
	## Connect to the orchestrator's camera signals and hand it the config
	## (the orchestrator uses it for the action sequence pauses).
	_orchestrator = orchestrator
	orchestrator.camera_config = config
	orchestrator.player_turn_ready.connect(_on_player_turn_ready)
	orchestrator.enemy_turn_ready.connect(_on_enemy_turn_ready)
	orchestrator.camera_shake_requested.connect(shake)
	orchestrator.action_category_selected.connect(_on_action_category_selected)
	orchestrator.cinematic_camera_started.connect(_on_cinematic_camera_started)
	orchestrator.action_category_hovered.connect(_on_action_category_hovered)
	orchestrator.action_category_unhovered.connect(_on_action_category_unhovered)
	orchestrator.action_menu_returned.connect(_on_action_menu_returned)
	orchestrator.target_selection_started.connect(_on_target_selection_started)
	orchestrator.action_shot_requested.connect(_on_action_shot_requested)


func compute_home() -> void:
	## Home shot from the config (or a default behind the party). Sets the fov.
	var home_preset: Resource = config.home if config and config.home else null
	if home_preset:
		_place_home(home_preset)
		if camera and home_preset.fov > 0:
			camera.fov = home_preset.fov
	else:
		_home_pos  = arena_center + Vector3(-7.0, 4.0, 2.2).rotated(Vector3.UP, arena_rotation_y)
		_home_look = arena_center + Vector3(2.0, 0.6, -0.3).rotated(Vector3.UP, arena_rotation_y)
		if camera:
			camera.fov = 40.0


func _place_home(preset: Resource) -> void:
	_home_pos  = arena_center + preset.position_offset.rotated(Vector3.UP, arena_rotation_y)
	_home_look = arena_center + preset.look_offset.rotated(Vector3.UP, arena_rotation_y)


func intro_orbit(duration: float, shortest: bool = false) -> void:
	## Sweep from wherever the camera is to the home shot. shortest = take the
	## short way round (dungeon: start from the player's eyes inside a room).
	compute_home()
	orbit_to(_home_pos, duration, shortest)


func stop() -> void:
	## Kill every camera tween (end of combat, host leaving).
	if _tween and _tween.is_valid():
		_tween.kill()
	if _shake_tween and _shake_tween.is_valid():
		_shake_tween.kill()
	_last_shot = []


# =============================================================
# Camera moves
# =============================================================

func shake(intensity: float = 0.15, duration: float = 0.3) -> void:
	## Shake through the camera's h/v offsets, on top of whatever shot is playing.
	if not camera:
		return
	if _shake_tween and _shake_tween.is_valid():
		_shake_tween.kill()
	_shake_tween = create_tween()
	var steps: int = int(duration / 0.04)
	for _i in range(steps):
		_shake_tween.tween_property(camera, "h_offset", randf_range(-intensity, intensity), 0.04)
		_shake_tween.parallel().tween_property(camera, "v_offset", randf_range(-intensity, intensity), 0.04)
	_shake_tween.tween_property(camera, "h_offset", 0.0, 0.04)
	_shake_tween.parallel().tween_property(camera, "v_offset", 0.0, 0.04)


func move_to(target_pos: Vector3, look_at_pos: Vector3, duration: float = 0.5) -> void:
	if not camera:
		return
	_last_shot = []
	if _tween and _tween.is_valid():
		_tween.kill()
	if duration <= 0.0:
		_set_pose(target_pos, look_at_pos)  # Hard cut
		return
	var start_pos:  Vector3 = camera.global_position
	var start_look: Vector3 = camera.global_position + (-camera.global_transform.basis.z * 5.0)
	_tween = create_tween()
	_tween.set_ease(Tween.EASE_IN_OUT)
	_tween.set_trans(Tween.TRANS_CUBIC)
	var steps: int     = maxi(int(duration / 0.03), 2)
	var step_time: float = duration / steps
	for i in range(steps + 1):
		var t: float    = float(i) / float(steps)
		var pos: Vector3  = start_pos.lerp(target_pos, t)
		var look: Vector3 = start_look.lerp(look_at_pos, t)
		_tween.tween_callback(_set_pose.bind(pos, look))
		if i < steps:
			_tween.tween_interval(step_time)


func orbit_to(target_pos: Vector3, duration: float = 1.5, shortest: bool = false) -> void:
	## Arc around the arena centre, always looking at it. By default the sweep
	## turns at least a quarter circle (battle intro); shortest takes the short arc.
	if not camera:
		return
	_last_shot = []
	if _tween and _tween.is_valid():
		_tween.kill()
	var start_offset: Vector3 = camera.global_position - arena_center
	var end_offset:   Vector3 = target_pos - arena_center
	var start_angle:  float   = atan2(start_offset.x, start_offset.z)
	var start_radius: float   = Vector2(start_offset.x, start_offset.z).length()
	var start_height: float   = start_offset.y
	if shortest:
		# The leader's model spawns where the camera stands (dungeon: the player's
		# eyes): start just above the heads rather than inside one.
		start_height += 0.8
	var end_angle:    float   = atan2(end_offset.x, end_offset.z)
	var end_radius:   float   = Vector2(end_offset.x, end_offset.z).length()
	var end_height:   float   = end_offset.y
	var angle_diff:   float   = orbit_angle(start_angle, end_angle, shortest)
	_tween = create_tween()
	var steps:     int   = maxi(int(duration / 0.025), 2)
	var step_time: float = duration / steps
	for i in range(steps + 1):
		var t:      float = float(i) / float(steps)
		var st:     float = t * t * (3.0 - 2.0 * t)
		# Short arcs start among the party (dungeon: at the player's eyes): rise
		# above the heads first, then swing round.
		var at:     float  = smoothstep(0.3, 1.0, t) if shortest else st
		var ht:     float  = 1.0 - pow(1.0 - minf(t / 0.4, 1.0), 3.0) if shortest else st
		var angle:  float  = start_angle + angle_diff * at
		var radius: float  = lerpf(start_radius, end_radius, at)
		var height: float  = lerpf(start_height, end_height, ht)
		var pos:    Vector3 = Vector3(sin(angle) * radius, height, cos(angle) * radius) + arena_center
		var look:   Vector3 = arena_center + Vector3(0, 0.5, 0)
		_tween.tween_callback(_set_pose.bind(pos, look))
		if i < steps:
			_tween.tween_interval(step_time)


static func orbit_angle(start_angle: float, end_angle: float, shortest: bool) -> float:
	## Signed sweep from start_angle to end_angle (radians).
	if shortest:
		return wrapf(end_angle - start_angle, -PI, PI)
	var diff: float = end_angle - start_angle
	while diff < 0.0:
		diff += TAU
	if diff < PI * 0.5:
		diff += TAU
	return diff


func reset_camera(duration: float = 0.3) -> void:
	compute_home()
	if _home_pos != Vector3.ZERO:
		move_to(_home_pos, _home_look, duration)


func apply_preset(preset: Resource, entity: CombatEntity = null, mirror: bool = false,
		duration_override: float = -1.0) -> void:
	## Move to a preset anchored on an entity (arena center if null). mirror flips a
	## shot written for the player side to the enemy side. duration_override 0 = cut.
	if not preset or not camera:
		return
	var shot: Array = [preset, entity, mirror]
	if shot == _last_shot:
		return
	var anchor: Vector3 = get_entity_anchor(entity)
	var pos_offset: Vector3 = preset.position_offset
	var look_offset: Vector3 = preset.look_offset
	if mirror:
		pos_offset.x = -pos_offset.x
		look_offset.x = -look_offset.x
	var cam_pos:  Vector3 = anchor + pos_offset.rotated(Vector3.UP, arena_rotation_y)
	var look_pos: Vector3 = anchor + look_offset.rotated(Vector3.UP, arena_rotation_y)
	if preset.fov > 0:
		camera.fov = preset.fov
	var duration: float = preset.transition_duration if duration_override < 0.0 else duration_override
	if preset.transition_type == 1 and duration > 0.0:
		orbit_to(cam_pos, duration)
	else:
		move_to(cam_pos, look_pos, duration)
	_last_shot = shot


func get_entity_anchor(entity: CombatEntity = null) -> Vector3:
	## The entity's model position (world space), or the arena center.
	if entity and _orchestrator:
		var sprite: Node3D = _orchestrator.get_entity_sprite(entity)
		if sprite and is_instance_valid(sprite):
			return sprite.global_position
	return arena_center


func _set_pose(pos: Vector3, look: Vector3) -> void:
	if camera and is_instance_valid(camera):
		camera.global_position = pos
		camera.look_at(look)


## Turns around `pivot` to a pose (yaw and pitch in radians): the radius, the height and
## the aim change together, so the camera never cuts through the pivot, and between two
## shots that show it at the same place of the screen it does not leave that place.
func swing_to(pivot: Vector3, position: Vector3, yaw: float, pitch: float, fov: float,
		duration: float) -> void:
	if not camera:
		return
	_last_shot = []
	if _tween and _tween.is_valid():
		_tween.kill()
	var from: Dictionary = _get_swing_pose(pivot, camera.global_position,
		camera.global_rotation.y, camera.global_rotation.x, camera.fov)
	var to: Dictionary = _get_swing_pose(pivot, position, yaw, pitch, fov)
	if absf(from.yaw) > _IN_VIEW:
		# Nothing to keep in the picture (after a blow at the other end of the arena): the
		# view takes its own shortest way, or it would add the two turns.
		var turn: float = wrapf(yaw - camera.global_rotation.y, -PI, PI)
		from.yaw = to.yaw - turn + wrapf(to.angle - from.angle, -PI, PI)
	if duration <= 0.0:
		_set_swing_pose(1.0, pivot, from, to)
		return
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(_set_swing_pose.bind(pivot, from, to), 0.0, 1.0, duration)


## A pose told from the pivot: where the camera stands around it, and how far from it
## the lens points ("yaw" and "pitch" are 0 when it looks straight at the pivot).
static func _get_swing_pose(pivot: Vector3, position: Vector3, yaw: float, pitch: float,
		fov: float) -> Dictionary:
	var offset: Vector3 = position - pivot
	var radius: float = maxf(Vector2(offset.x, offset.z).length(), _CLOSEST)
	var angle: float = atan2(offset.x, offset.z)
	return {"angle": angle, "radius": radius, "height": offset.y, "fov": fov,
		"yaw": wrapf(yaw - angle, -PI, PI), "pitch": pitch + atan2(offset.y, radius)}


func _set_swing_pose(t: float, pivot: Vector3, from: Dictionary, to: Dictionary) -> void:
	if not is_instance_valid(camera):
		return
	var angle: float = lerp_angle(from.angle, to.angle, t)
	# Steps back once behind the hero (a wide turn would go through the walls), but rises
	# at once, over the heads of the others. The way in is the same, backwards.
	var early: float = 1.0 - pow(1.0 - t, 2.0)
	var late: float = t * t
	var radius: float = lerpf(from.radius, to.radius, late if to.radius > from.radius else early)
	var height: float = lerpf(from.height, to.height, early if to.height > from.height else late)
	camera.global_position = pivot + Vector3(sin(angle) * radius, height, cos(angle) * radius)
	camera.global_rotation = Vector3(lerpf(from.pitch, to.pitch, t) - atan2(height, radius),
		angle + lerpf(from.yaw, to.yaw, t), 0.0)
	camera.fov = lerpf(from.fov, to.fov, t)


## A shot of the hero who plays, seen at config.menu_hero_at with the menu beside. `is_open`:
## a list is open, the camera comes closer.
func _show_menu_shot(preset: Resource, entity: CombatEntity, is_open: bool = false) -> void:
	if not preset or not camera or not entity:
		return
	var shot: Array = [preset, entity, is_open]
	if shot == _last_shot:
		return
	var pivot: Vector3 = get_entity_anchor(entity) + Vector3.UP * preset.look_offset.y
	var offset: Vector3 = preset.position_offset - Vector3.UP * preset.look_offset.y
	if is_open:
		offset *= config.menu_list_closeness
	var pose: Transform3D = _find_clear_pose(pivot, offset, preset.fov, entity)
	var angles: Vector3 = pose.basis.get_euler()
	swing_to(pivot, pose.origin, angles.y, angles.x, preset.fov, preset.transition_duration)
	_last_shot = shot


## The pose at `offset` from the pivot, turned towards the front of the hero, then to the
## other side, if a fighter stands before the lens.
func _find_clear_pose(pivot: Vector3, offset: Vector3, fov: float, entity: CombatEntity) -> Transform3D:
	var others: Array[Vector3] = []
	if _orchestrator:
		others = _orchestrator.get_other_positions(entity)
	var full_angle: float = atan2(offset.z, offset.x)  # 0 = in front of the heroes, who look at +X
	var reach: float = Vector2(offset.x, offset.z).length()
	var best := Transform3D.IDENTITY
	var best_room: float = -1.0
	for share in _ANGLES:
		var angle: float = full_angle * share
		var turned := Vector3(cos(angle) * reach, offset.y, sin(angle) * reach)
		var pose: Transform3D = _frame_pivot(pivot, turned.rotated(Vector3.UP, arena_rotation_y), fov)
		var room: float = _measure_room(pose.origin, pivot, others)
		if room >= _CLEAR_SIGHT:
			return pose
		if room > best_room:
			best_room = room
			best = pose
	return best


## Looks along -offset, moved sideways so that the pivot shows at config.menu_hero_at.
func _frame_pivot(pivot: Vector3, offset: Vector3, fov: float) -> Transform3D:
	var facing: Basis = Basis.looking_at(-offset)
	var screen: Vector2 = camera.get_viewport().get_visible_rect().size
	var half_height: float = tan(deg_to_rad(fov) / 2.0) * offset.length()
	var at: Vector2 = (config.menu_hero_at * 2.0 - Vector2.ONE) * half_height
	var pivot_in_view := Vector3(at.x * screen.x / screen.y, -at.y, -offset.length())
	return Transform3D(facing, pivot - facing * pivot_in_view)


## Smallest distance, on the ground, between the others and the line from `lens` to `pivot`.
static func _measure_room(lens: Vector3, pivot: Vector3, others: Array[Vector3]) -> float:
	var room: float = INF
	var from := Vector2(lens.x, lens.z)
	var to := Vector2(pivot.x, pivot.z)
	for other in others:
		var at := Vector2(other.x, other.z)
		room = minf(room, at.distance_to(Geometry2D.get_closest_point_to_segment(at, from, to)))
	return room


## Behind the party, high enough to see every fighter: the home shot, reached by turning
## around the hero who plays.
func _show_battlefield(entity: CombatEntity) -> void:
	var preset: Resource = config.home
	var shot: Array = [preset, null, false]
	if not preset or not camera or shot == _last_shot:
		return
	_place_home(preset)
	var angles: Vector3 = Basis.looking_at(_home_look - _home_pos).get_euler()
	swing_to(get_entity_anchor(entity), _home_pos, angles.y, angles.x, preset.fov, config.target_swing_time)
	_last_shot = shot


func _get_category_preset(action_type: int) -> Resource:
	if not config:
		return null
	match action_type:
		Enums.CombatAction.ATTACK:
			return config.attack
		Enums.CombatAction.SKILL:
			return config.skill
		Enums.CombatAction.ITEM:
			return config.item
		Enums.CombatAction.DEFEND:
			return config.defend
		Enums.CombatAction.FLEE:
			return config.flee
	return null


# =============================================================
# Orchestrator signal handlers
# =============================================================

func _on_player_turn_ready(entity: CombatEntity) -> void:
	_hover_action = -1
	_target_select = false
	_is_list_open = false
	_menu_preset = config.player_turn if config else null
	_show_menu_shot(_menu_preset, entity)


func _on_enemy_turn_ready(_entity: CombatEntity) -> void:
	_target_select = false
	# With the action sequence the enemy's side shot takes over; skip the home shot
	if config and config.action_sequence_enabled and config.enemy_turns_use_sequence:
		return
	reset_camera(0.5)


func _on_action_category_selected(action_type: int, entity: CombatEntity) -> void:
	var preset: Resource = _get_category_preset(action_type)
	if not preset:
		return
	_hover_action = -1
	_menu_preset = preset
	_is_list_open = action_type not in [Enums.CombatAction.DEFEND, Enums.CombatAction.FLEE]
	_show_menu_shot(preset, entity, _is_list_open)


func _on_action_category_hovered(action_type: int, entity: CombatEntity) -> void:
	## Preview the camera angle of the hovered top-level action.
	if not config or not config.preview_on_hover:
		return
	var preset: Resource = _get_category_preset(action_type)
	if not preset:
		return
	_hover_action = action_type
	_show_menu_shot(preset, entity)


func _on_action_category_unhovered(action_type: int) -> void:
	if action_type != _hover_action:
		return
	_hover_action = -1
	# Deferred: moving straight to the next button hovers it in the same frame
	_return_to_menu_camera.call_deferred()


func _return_to_menu_camera() -> void:
	if _hover_action != -1 or _target_select or not _orchestrator:
		return
	_show_menu_shot(_menu_preset, _orchestrator.get_active_entity(), _is_list_open)


func _on_action_menu_returned(_entity: CombatEntity) -> void:
	_target_select = false
	_is_list_open = false
	_menu_preset = config.player_turn if config else null
	_return_to_menu_camera()


func _on_target_selection_started(entity: CombatEntity, target_type: int) -> void:
	## The whole battlefield from behind the party, or the party seen from the front when
	## the action is meant for allies. The camera then keeps still, so that nobody slides
	## from under the mouse.
	_hover_action = -1
	_target_select = true
	if not config or target_type == Enums.TargetType.SELF:
		return
	if target_type in [Enums.TargetType.SINGLE_ALLY, Enums.TargetType.ALL_ALLIES]:
		apply_preset(config.action_impact_area, null, true)
		return
	_show_battlefield(entity)


func _on_action_shot_requested(kind: String, anchor: CombatEntity, mirror: bool, cut: bool) -> void:
	## Shots of the action sequence (attacker, projectile flight, impact).
	_target_select = false
	if not config:
		return
	var preset: Resource = null
	match kind:
		"windup":
			preset = config.action_windup
		"travel":
			preset = config.action_travel
		"impact":
			preset = config.action_impact
		"impact_area":
			preset = config.action_impact_area
	if preset:
		apply_preset(preset, anchor, mirror, 0.0 if cut else -1.0)


func _on_cinematic_camera_started() -> void:
	_target_select = false
	_last_shot = []
	if _tween and _tween.is_valid():
		_tween.kill()
