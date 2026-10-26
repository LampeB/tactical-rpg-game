extends CharacterBody3D
## Party leader representation in the 3D dungeon world.
## First-person: the mouse turns the body (yaw) and tips the view (pitch), and
## movement follows the body's own basis, so forward is wherever you look.
## Displays all squad members as CSG models: the leader on the CharacterBody3D
## and up to two followers trailing behind via a position-history buffer.
## The models are HIDDEN in first person but the nodes keep tracking, because
## all three use the same CSGCharacterFactory models as BattleSprite: the combat
## transition spawns BattleSprites at follower world positions and they continue
## walking to their combat slots without a visible swap.

const SPEED    := 6.0
const GRAVITY  := 20.0
const CAP_H    := 1.8
const CAP_R    := 0.3

## Radians of look per pixel of mouse movement.
const MOUSE_SENS:  float = 0.0022
## How far the view may tip before it would roll past vertical.
const PITCH_LIMIT: float = 1.45

## Seconds each follower lags behind the character ahead of it.
const FOLLOW_DELAY_STEP:  float = 0.3
## How many seconds of position history to retain (must cover all follower delays).
const HISTORY_MAX_TIME:   float = 1.2

var _visual_model:        Node3D       = null
var _lead_animator:       ModelAnimator = null

## Node3D containers for party followers (indices 0 = slot 1, 1 = slot 2).
var _follower_nodes:      Array        = []
## ModelAnimator for each follower, parallel array to _follower_nodes.
var _follower_animators:  Array        = []

var _accum_time:          float        = 0.0
var _history_times:       Array[float]   = []
var _history_positions:   Array[Vector3] = []

## Pitch of the first-person view, in radians. Yaw lives on the body itself so
## movement and the model face where the player looks; pitch is read by
## dungeon_world when it places the camera.
var look_pitch:           float        = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion: InputEventMouseMotion = event
		rotate_y(-motion.relative.x * MOUSE_SENS)
		look_pitch = clampf(look_pitch - motion.relative.y * MOUSE_SENS,
							-PITCH_LIMIT, PITCH_LIMIT)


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

	# Movement is relative to where the player is looking. The body carries the
	# yaw, so its own basis gives forward and right — simpler than the fixed
	# isometric vectors this replaces, which assumed a camera at a 45 degree
	# corner and broke the moment the view could turn.
	var fwd: Vector3 = -global_transform.basis.z
	var rgt: Vector3 = global_transform.basis.x
	fwd.y = 0.0
	rgt.y = 0.0
	var dir := fwd.normalized() * (-raw.y) + rgt.normalized() * raw.x
	if dir.length_squared() > 0.0:
		dir = dir.normalized()

	velocity.x = dir.x * SPEED
	velocity.z = dir.z * SPEED
	move_and_slide()

	# Record position history for follower tracking.
	_accum_time += delta
	_history_times.append(_accum_time)
	_history_positions.append(global_position)
	while _history_times.size() > 1 and _accum_time - _history_times[0] > HISTORY_MAX_TIME:
		_history_times.remove_at(0)
		_history_positions.remove_at(0)

	# Lead walking animation.
	var is_moving: bool = velocity.length_squared() > 0.1
	if _lead_animator:
		_lead_animator.set_walking(is_moving)

	_update_followers()


## Hides the party's own models for the first-person view.
##
## The follower NODES keep existing and keep tracking — only their visuals go.
## That matters: get_party_world_positions() reads node positions, and the
## combat bridge spawns BattleSprites there so entering a fight has no visible
## pop. Hiding the meshes leaves that mechanism intact.
func _apply_first_person_visibility() -> void:
	if _visual_model and is_instance_valid(_visual_model):
		_visual_model.visible = false
	for i in range(_follower_nodes.size()):
		var node: Node3D = _follower_nodes[i]
		if is_instance_valid(node):
			node.visible = false


## Returns world positions of all visible party members (leader first, then followers).
## Call BEFORE hiding or disabling the player so positions are current.
func get_party_world_positions() -> Array[Vector3]:
	var positions: Array[Vector3] = [global_position]
	for i in range(_follower_nodes.size()):
		var node: Node3D = _follower_nodes[i]
		if is_instance_valid(node):
			positions.append(node.global_position)
	return positions


## Teleports the whole party: the leader lands at pos and the followers slot
## in staggered BEHIND him along -facing_dir. The position-history buffer is
## reseeded with a short backwards trail so trailing resumes seamlessly.
## Used after combat: the leader stays where the fight ended instead of
## snapping back to the room entrance.
func teleport_party(pos: Vector3, facing_dir: Vector3) -> void:
	var flat_dir: Vector3 = Vector3(facing_dir.x, 0.0, facing_dir.z)
	if flat_dir.length_squared() < 0.25:
		flat_dir = Vector3(1, 0, 0)
	flat_dir = flat_dir.normalized()
	global_position = Vector3(pos.x, global_position.y, pos.z)
	velocity = Vector3.ZERO
	_history_times.clear()
	_history_positions.clear()
	var steps: int = _follower_nodes.size() + 1
	for i in range(steps, -1, -1):
		_history_times.append(_accum_time - i * FOLLOW_DELAY_STEP)
		_history_positions.append(global_position - flat_dir * 1.4 * float(i))
	_update_followers()


## Rebuild the visual model — call after the party is first available.
func refresh_visuals() -> void:
	_build_visuals()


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
	# Free lead visual.
	if _visual_model and is_instance_valid(_visual_model):
		_visual_model.queue_free()
		_visual_model = null
	if _lead_animator and is_instance_valid(_lead_animator):
		_lead_animator.queue_free()
	_lead_animator = null

	# Free follower nodes.
	for i in range(_follower_nodes.size()):
		var node: Node3D = _follower_nodes[i]
		if is_instance_valid(node):
			node.queue_free()
	_follower_nodes.clear()
	_follower_animators.clear()

	if not GameManager.party or GameManager.party.squad.is_empty():
		_build_fallback_capsule()
		_apply_first_person_visibility()
		return

	var squad: Array    = GameManager.party.squad
	var roster: Dictionary = GameManager.party.roster

	# Lead character (squad slot 0).
	var char_data_0: CharacterData = roster.get(squad[0])
	if char_data_0:
		_visual_model = CSGCharacterFactory.create_from_character(char_data_0)
		add_child(_visual_model)
		_lead_animator = ModelAnimator.new()
		add_child(_lead_animator)
		_lead_animator.setup(_visual_model)
	else:
		_build_fallback_capsule()

	# Follower characters (squad slots 1 and 2, if they exist).
	for i in range(1, mini(squad.size(), 3)):
		var char_id: String = squad[i]
		var char_data: CharacterData = roster.get(char_id)
		var follower: Node3D = Node3D.new()
		add_child(follower)
		_follower_nodes.append(follower)

		var model: Node3D
		if char_data:
			model = CSGCharacterFactory.create_from_character(char_data)
		else:
			model = _make_fallback_model()
		follower.add_child(model)

		var anim: ModelAnimator = ModelAnimator.new()
		follower.add_child(anim)
		anim.setup(model)
		_follower_animators.append(anim)

	_apply_first_person_visibility()


func _build_fallback_capsule() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.75, 0.20)
	var mesh := CapsuleMesh.new()
	mesh.height = CAP_H
	mesh.radius = CAP_R
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = Vector3(0.0, CAP_H / 2.0, 0.0)
	add_child(inst)
	_visual_model = inst


func _make_fallback_model() -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.55, 0.75)
	var mesh := CapsuleMesh.new()
	mesh.height = CAP_H
	mesh.radius = CAP_R
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = Vector3(0.0, CAP_H / 2.0, 0.0)
	return inst


# --- follower update ---

func _update_followers() -> void:
	for i in range(_follower_nodes.size()):
		var follower: Node3D = _follower_nodes[i]
		if not is_instance_valid(follower):
			continue
		var delay: float   = (i + 1) * FOLLOW_DELAY_STEP
		var past_pos: Vector3 = _world_pos_at_delay(delay)
		var prev_pos: Vector3 = follower.global_position
		follower.global_position = past_pos
		var follower_moving: bool = past_pos.distance_to(prev_pos) > 0.001
		if i < _follower_animators.size():
			var anim: ModelAnimator = _follower_animators[i]
			if anim:
				anim.set_walking(follower_moving)


func _world_pos_at_delay(delay: float) -> Vector3:
	var target_t: float = _accum_time - delay
	for i in range(_history_times.size() - 1, -1, -1):
		if _history_times[i] <= target_t:
			return _history_positions[i]
	return global_position
