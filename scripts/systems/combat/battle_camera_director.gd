class_name BattleCameraDirector
extends Node
## Moves a combat camera between the presets of a BattleCameraConfig in answer
## to CombatOrchestrator signals: menu browsing, target choice, action shots,
## shake. Shared by the classic battle scene and the dungeon combat bridge.
## Positions are world space: arena_center and the models' global positions.

## The camera this director moves.
var camera: Camera3D = null
## BattleCameraConfig (presets + action sequence settings). Null = no camera moves.
var config: Resource = null
## World-space arena centre and arena rotation (same values as the orchestrator).
var arena_center: Vector3 = Vector3.ZERO
var arena_rotation_y: float = 0.0
## Fallback slot of the first hero when the config has no player_turn preset.
var fallback_player_slot: Vector3 = Vector3(-3.0, 0, 0)

var _orchestrator: Node = null
var _tween: Tween = null
var _shake_tween: Tween = null
var _home_pos: Vector3 = Vector3.ZERO
var _home_look: Vector3 = Vector3.ZERO
var _menu_preset: Resource = null  ## Preset the menu camera rests on (player_turn or the chosen category)
var _last_preset: Resource = null  ## Last preset applied (skip re-applying the same shot)
var _last_entity: CombatEntity = null  ## Anchor entity of the last preset
var _last_mirror: bool = false  ## Whether the last preset was mirrored
var _hover_action: int = -1  ## Top-level action currently hovered (-1 = none)
var _hover_target: CombatEntity = null  ## Single target currently hovered
var _target_select: bool = false  ## Target selection is on screen
var _target_type: int = -1  ## Target type of the action being targeted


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
	orchestrator.target_hovered.connect(_on_target_hovered)
	orchestrator.action_shot_requested.connect(_on_action_shot_requested)


func compute_home() -> void:
	## Home shot from the config (or a default behind the party). Sets the fov.
	var home_preset: Resource = config.home if config and config.home else null
	if home_preset:
		_home_pos  = arena_center + home_preset.position_offset.rotated(Vector3.UP, arena_rotation_y)
		_home_look = arena_center + home_preset.look_offset.rotated(Vector3.UP, arena_rotation_y)
		if camera and home_preset.fov > 0:
			camera.fov = home_preset.fov
	else:
		_home_pos  = arena_center + Vector3(-7.0, 4.0, 2.2).rotated(Vector3.UP, arena_rotation_y)
		_home_look = arena_center + Vector3(2.0, 0.6, -0.3).rotated(Vector3.UP, arena_rotation_y)
		if camera:
			camera.fov = 40.0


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
	_last_preset = null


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
	_last_preset = null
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
	_last_preset = null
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
	if preset == _last_preset and entity == _last_entity and mirror == _last_mirror:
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
	_last_preset = preset
	_last_entity = entity
	_last_mirror = mirror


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


func _move_behind_entity(entity: CombatEntity) -> void:
	var preset: Resource = config.player_turn if config and config.player_turn else null
	if preset:
		apply_preset(preset, entity)
	else:
		var cam_pos:  Vector3 = arena_center + (fallback_player_slot + Vector3(-3.5, 2.5, 1.5)).rotated(Vector3.UP, arena_rotation_y)
		var look_pos: Vector3 = arena_center + Vector3(3.0, 0.5, 0.0).rotated(Vector3.UP, arena_rotation_y)
		move_to(cam_pos, look_pos, 0.6)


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
	_hover_target = null
	_target_select = false
	_menu_preset = config.player_turn if config else null
	_move_behind_entity(entity)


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
	apply_preset(preset, entity)


func _on_action_category_hovered(action_type: int, entity: CombatEntity) -> void:
	## Preview the camera angle of the hovered top-level action.
	if not config or not config.preview_on_hover:
		return
	var preset: Resource = _get_category_preset(action_type)
	if not preset:
		return
	_hover_action = action_type
	apply_preset(preset, entity)


func _on_action_category_unhovered(action_type: int) -> void:
	if action_type != _hover_action:
		return
	_hover_action = -1
	# Deferred: moving straight to the next button hovers it in the same frame
	_return_to_menu_camera.call_deferred()


func _return_to_menu_camera() -> void:
	if _hover_action != -1 or _target_select or not _orchestrator:
		return
	if _menu_preset:
		apply_preset(_menu_preset, _orchestrator.get_active_entity())


func _on_action_menu_returned(_entity: CombatEntity) -> void:
	_target_select = false
	_menu_preset = config.player_turn if config else null
	_return_to_menu_camera()


func _on_target_selection_started(entity: CombatEntity, target_type: int) -> void:
	_hover_action = -1
	_hover_target = null
	_target_select = true
	_target_type = target_type
	_apply_target_base_camera(entity)


func _apply_target_base_camera(entity: CombatEntity) -> void:
	## Framing while choosing a target: over the shoulder towards the enemies, or the
	## party seen from the front when the action is meant for allies.
	if not config:
		return
	if _target_type == Enums.TargetType.SELF:
		return
	if _target_type in [Enums.TargetType.SINGLE_ALLY, Enums.TargetType.ALL_ALLIES]:
		apply_preset(config.action_impact_area, null, true)
		return
	apply_preset(config.target_select, entity)


func _on_target_hovered(target: CombatEntity) -> void:
	## Frame a single hovered target; leaving it returns to the wide shot.
	if not config or not _target_select:
		return
	if target == null:
		_hover_target = null
		_return_to_target_base_camera.call_deferred()
		return
	var preset: Resource = config.ally_focus if target.is_player else config.target_focus
	if not preset:
		return
	_hover_target = target
	apply_preset(preset, target)


func _return_to_target_base_camera() -> void:
	if not _target_select or _hover_target != null or not _orchestrator:
		return
	_apply_target_base_camera(_orchestrator.get_active_entity())


func _on_action_shot_requested(kind: String, anchor: CombatEntity, mirror: bool, cut: bool) -> void:
	## Shots of the action sequence (attacker, projectile flight, impact).
	_target_select = false
	_hover_target = null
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
	_last_preset = null
	if _tween and _tween.is_valid():
		_tween.kill()
