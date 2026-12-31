extends CharacterBody3D
## Party leader representation in the 3D dungeon world.
## Third person: the mouse turns the body (yaw) and tips the view (pitch);
## dungeon_world places the follow camera behind the leader from both.
## Movement follows the body's own basis, so forward is where the camera looks.
## Displays all squad members as CSG models: the leader on the CharacterBody3D
## and up to two followers trailing behind via a position-history buffer.
## All three use the same CSGCharacterFactory models as BattleSprite: the
## combat transition spawns BattleSprites at the party's world positions and
## they walk to their combat slots without a visible swap.

const SPEED    := 6.0
const GRAVITY  := 20.0
const CAP_H    := 1.8
const CAP_R    := 0.3

## How much thinner the body is that looks for a way out of a corner, in metres, and the
## turns of the step it tries, in radians. The way must be free for several steps: one step
## at a slant goes less far into a wall than the margin, and would pass for a way out.
const SLIP_MARGIN := 0.03
const SLIP_TURNS: Array[float] = [0.0, 0.5, -0.5, 1.0, -1.0]
const SLIP_STEPS_AHEAD := 4.0

## Radians of look per pixel of mouse movement.
const MOUSE_SENS:  float = 0.0022
## View pitch range, in radians: down to PITCH_MIN (camera high above the
## party), up to PITCH_MAX (camera low behind it, still above the floor).
const PITCH_MIN:   float = -1.2
const PITCH_MAX:   float = 0.2
## Starting pitch: looking a little down on the party.
const PITCH_DEFAULT: float = -0.35

## Sideways step of the followers off the leader's track (slot 1 right, slot 2
## left), so the third-person camera behind the party sees all three.
const FOLLOWER_SIDE_OFFSET: float = 0.9
## Seconds each follower lags behind the character ahead of it.
const FOLLOW_DELAY_STEP:  float = 0.3
## Distance between two party members lined up by teleport_party, when no wall is near.
const TELEPORT_SPACING:   float = 1.4
## How many seconds of position history to retain (must cover all follower delays).
const HISTORY_MAX_TIME:   float = 1.2

var _visual_model:        Node3D       = null
var _lead_animator:       ModelAnimator = null
## Model of each hero shown, by character id.
var _models:              Dictionary   = {}

## Node3D containers for party followers (indices 0 = slot 1, 1 = slot 2).
var _follower_nodes:      Array        = []
## ModelAnimator for each follower, parallel array to _follower_nodes.
var _follower_animators:  Array        = []

## Last trail point of each follower (before its side step), to tell walking
## from turning.
var _follower_trail:      Array[Vector3] = []
var _accum_time:          float        = 0.0
## Reused by _slip_out_of_corner.
var _slim_query:          PhysicsShapeQueryParameters3D = null
## Reused by _step_short_of_wall for every follower and tick.
var _wall_ray:            PhysicsRayQueryParameters3D = null
var _history_times:       Array[float]   = []
var _history_positions:   Array[Vector3] = []

## Pitch of the view, in radians. Yaw lives on the body itself so movement
## and the model face where the camera looks; pitch is read by dungeon_world
## when it places the camera.
var look_pitch:           float        = PITCH_DEFAULT
## What the party walks on, for the sound of its steps.
var floor_kind:           StringName   = Footsteps.STONE


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion: InputEventMouseMotion = event
		rotate_y(-motion.relative.x * MOUSE_SENS)
		look_pitch = clampf(look_pitch - motion.relative.y * MOUSE_SENS,
							PITCH_MIN, PITCH_MAX)


func _ready() -> void:
	_build_collision()
	_build_visuals()
	EventBus.inventory_changed.connect(_on_inventory_changed)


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
	var before: Vector3 = global_position
	move_and_slide()
	if dir != Vector3.ZERO:
		_slip_out_of_corner(before, dir * SPEED * delta)

	# Record position history for follower tracking.
	_accum_time += delta
	_history_times.append(_accum_time)
	_history_positions.append(global_position)
	while _history_times.size() > 1 and _accum_time - _history_times[0] > HISTORY_MAX_TIME:
		_history_times.remove_at(0)
		_history_positions.remove_at(0)

	# Lead walking animation.
	# Not the fall: the party arrives in the village from above the ground.
	var is_moving: bool = Vector2(velocity.x, velocity.z).length_squared() > 0.1
	if _lead_animator:
		_lead_animator.set_walking(is_moving)

	_update_followers()


## move_and_slide() can hold the body still between two boxes that touch (a wall and the side
## of a piece of furniture), whatever way the player pushes. When it does, the leader takes the
## step if a slightly thinner body has room ahead, or the same step turned to one side.
## Pushing into a wall leaves no room ahead: the leader stands still.
func _slip_out_of_corner(before: Vector3, step: Vector3) -> void:
	var moved: Vector3 = global_position - before
	moved.y = 0.0
	if moved.length() > step.length() * 0.1:
		return
	if _slim_query == null:
		var slim := CapsuleShape3D.new()
		slim.radius = CAP_R - SLIP_MARGIN
		slim.height = CAP_H - SLIP_MARGIN * 4.0
		_slim_query = PhysicsShapeQueryParameters3D.new()
		_slim_query.shape = slim
		_slim_query.collision_mask = collision_mask
		_slim_query.exclude = [get_rid()]
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for turn: float in SLIP_TURNS:
		var way: Vector3 = step.rotated(Vector3.UP, turn) * cos(turn)
		_slim_query.transform = Transform3D(Basis(), global_position + way * SLIP_STEPS_AHEAD + Vector3(0.0, CAP_H / 2.0 + SLIP_MARGIN, 0.0))
		if space.intersect_shape(_slim_query, 1).is_empty():
			global_position += way
			return


## A step from a point of the trail, shortened in front of a wall so a follower
## (and the BattleSprite spawned where it stands) never ends up inside one.
func _step_short_of_wall(trail_pos: Vector3, step: Vector3) -> Vector3:
	var world: World3D = get_world_3d() if is_inside_tree() else null
	if world == null:
		return step
	var from: Vector3 = trail_pos + Vector3(0.0, CAP_H / 2.0, 0.0)
	var reach: Vector3 = step * (1.0 + CAP_R / FOLLOWER_SIDE_OFFSET)
	if _wall_ray == null:
		_wall_ray = PhysicsRayQueryParameters3D.new()
		_wall_ray.collision_mask = 1  # "world"
		_wall_ray.exclude = [get_rid()]
	_wall_ray.from = from
	_wall_ray.to = from + reach
	var hit: Dictionary = world.direct_space_state.intersect_ray(_wall_ray)
	if hit.is_empty():
		return step
	var hit_pos: Vector3 = hit["position"]
	var room: float = maxf(from.distance_to(hit_pos) - CAP_R, 0.0)
	return step.normalized() * minf(room, step.length())


## Hides each party model the camera is inside of, and shows the others: a
## wall can push the follow camera into a model. "Inside" is within `radius`
## on the ground plane and below the model's top; a camera high above the
## party (steep pitch) hides nothing. Combat hides the whole body instead.
func hide_models_near(camera_pos: Vector3, radius: float) -> void:
	if _visual_model and is_instance_valid(_visual_model):
		_visual_model.visible = not _camera_inside(camera_pos, global_position, radius)
	for i in range(_follower_nodes.size()):
		var node: Node3D = _follower_nodes[i]
		if is_instance_valid(node):
			node.visible = not _camera_inside(camera_pos, node.global_position, radius)


static func _camera_inside(camera_pos: Vector3, feet: Vector3, radius: float) -> bool:
	if camera_pos.y > feet.y + CAP_H + 0.2:
		return false
	return Vector2(feet.x - camera_pos.x, feet.z - camera_pos.z).length() <= radius


## Turns a party model for exploration: the character models face +Z, the
## body walks toward -Z, so the third-person camera would see their faces.
## Their name labels are hidden: the player knows their own party.
func _prepare_exploration_model(model: Node3D) -> void:
	model.rotation.y = PI
	var label: Node = model.get_node_or_null("NameLabel")
	if label is Node3D:
		(label as Node3D).visible = false


## Returns world positions of all party members (leader first, then
## followers), hidden models included: the combat bridge spawns there.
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
## reseeded with a short backwards trail, kept in front of any wall, so trailing resumes seamlessly.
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
	var trail: Vector3 = _step_short_of_wall(global_position, -flat_dir * TELEPORT_SPACING * steps)
	for i in range(steps, -1, -1):
		_history_times.append(_accum_time - i * FOLLOW_DELAY_STEP)
		_history_positions.append(global_position + trail * float(i) / float(steps))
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
	_models.clear()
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
	_follower_trail.clear()
	_follower_animators.clear()

	if not GameManager.party or GameManager.party.squad.is_empty():
		_build_fallback_capsule()
		return

	var squad: Array    = GameManager.party.squad
	var roster: Dictionary = GameManager.party.roster

	# Lead character (squad slot 0).
	var char_data_0: CharacterData = roster.get(squad[0])
	if char_data_0:
		_visual_model = CSGCharacterFactory.create_from_character(char_data_0)
		_show_items(_visual_model, squad[0])
		_prepare_exploration_model(_visual_model)
		add_child(_visual_model)
		_lead_animator = ModelAnimator.new()
		add_child(_lead_animator)
		_lead_animator.setup(_visual_model)
		_lead_animator.stepped.connect(_on_stepped.bind(true))
	else:
		_build_fallback_capsule()

	# Follower characters (squad slots 1 and 2, if they exist).
	for i in range(1, mini(squad.size(), 3)):
		var char_id: String = squad[i]
		var char_data: CharacterData = roster.get(char_id)
		var follower: Node3D = Node3D.new()
		add_child(follower)
		_follower_nodes.append(follower)
		_follower_trail.append(global_position)

		var model: Node3D
		if char_data:
			model = CSGCharacterFactory.create_from_character(char_data)
			_show_items(model, char_id)
		else:
			model = _make_fallback_model()
		_prepare_exploration_model(model)
		follower.add_child(model)

		var anim: ModelAnimator = ModelAnimator.new()
		follower.add_child(anim)
		anim.setup(model)
		anim.stepped.connect(_on_stepped.bind(false))
		_follower_animators.append(anim)


## The models go on walking on the spot while a fight or a panel holds the party.
func _on_stepped(is_leader: bool) -> void:
	if is_physics_processing():
		AudioManager.play_step(floor_kind, is_leader)


## Puts what the hero carries in their hands, and remembers whose model it is.
func _show_items(model: Node3D, char_id: String) -> void:
	_models[char_id] = model
	HeroGear.show_items(model, GameManager.party.grid_inventories.get(char_id))


## `char_id` is empty when any backpack may have changed.
func _on_inventory_changed(char_id: String) -> void:
	for id in _models:
		if (char_id.is_empty() or char_id == id) and is_instance_valid(_models[id]):
			_show_items(_models[id], id)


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
		var trail_pos: Vector3 = _world_pos_at_delay(delay)
		var side: float = FOLLOWER_SIDE_OFFSET if i % 2 == 0 else -FOLLOWER_SIDE_OFFSET
		var past_pos: Vector3 = trail_pos + _step_short_of_wall(trail_pos, global_transform.basis.x * side)
		follower.global_position = past_pos
		# Walking follows the trail, not the side step: turning in place
		# swings the followers around without a walk cycle.
		var follower_moving: bool = trail_pos.distance_to(_follower_trail[i]) > 0.001 \
			if i < _follower_trail.size() else false
		if i < _follower_trail.size():
			_follower_trail[i] = trail_pos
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
