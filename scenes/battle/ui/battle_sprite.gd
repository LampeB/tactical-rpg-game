extends Node3D
## Displays a 3D CSG model for a combat entity on the battlefield.
## Supports awaitable animations for sequenced combat flow.

signal animation_finished
signal attack_hit  ## Melee rush: the blade reaches the target (apply damage now).
signal strike_started(lead: float)  ## The weapon moves; the blow lands `lead` seconds later.
signal stepped  ## A foot down, running to or from the target.
signal rush_arrived  ## Melee rush: in striking distance, the slash starts.
signal rush_returning  ## Melee rush: the slash is over, running back.
signal clicked(entity: CombatEntity)
signal mouse_entered_sprite(entity: CombatEntity)
signal mouse_exited_sprite(entity: CombatEntity)

enum AttackAnimType { LUNGE, SLASH, BASH, SHOOT, CAST }
## Ready pose held while the player browses actions (hands on the weapon, mage hands, ...)
enum Stance { NEUTRAL, MELEE, SPELL, BOW, GUARD }

## Looping animation for each stance on skeleton-rigged models with play() (none in the game today). Missing = idle.
const STANCE_ANIMS: Dictionary = {
	Stance.MELEE: "sword_idle",
	Stance.SPELL: "spell_idle",
	Stance.BOW: "bow_aim",
	Stance.GUARD: "shield_idle",
}
## Looping pose clip (res://data/animations/) for each stance on pose-rig models.
const STANCE_CLIPS: Dictionary = {
	Stance.MELEE: "stance_melee",
	Stance.SPELL: "stance_spell",
	Stance.BOW: "stance_bow",
	Stance.GUARD: "stance_guard",
}
## Clips of the blows, one after the other when a skill strikes several times.
const SLASH_CLIPS: Array[String] = ["attack_slash", "attack_slash_back"]
const HEAVY_CLIP := "attack_heavy"
const ACTION_BLEND := 0.08  ## Blend time into an action (seconds)
const STAND_UP_BLEND := 0.3
const FALL_TIME := 1.6  ## From the last blow to the body lying on the ground, in the death clip
const STANCE_BLEND := 0.25  ## Blend time into a stance (seconds)

var _entity: CombatEntity
var _model: Node3D = null
var _click_area: Area3D = null
var _animator: ModelAnimator = null
var _stance: Stance = Stance.NEUTRAL
var _pose_player: PoseAnimPlayer = null
var _rushing: bool = false
var _strikes_left: int = 0
var _posed: bool = false  ## A clip holds the body: playing, or lying at the end of one
var _action_waited: bool = false  ## animation_finished is due when the clip playing says so
var _done_event: String = ""  ## Event of the clip that ends the action, "" for its last pose
var _was_down: bool = false  ## Already down when the battle started
var _own_copies: Array[Material] = []  ## Every material of the model, the glowing parts included

const RUSH_SPEED: float = 6.5        ## m/s running to and from the target
const RUSH_STOP_DISTANCE: float = 1.55  ## stop this far from the target (the slash lunges ~0.4 m)
const RUSH_TURN_TIME: float = 0.18
const RUN_STEP_TIME: float = 0.333   ## between two feet down, in the run clip (two steps in 0.667 s)
const DRAW_BACK_TIME: float = 0.25   ## a body without an attack clip draws back,
const THROW_TIME: float = 0.12       ## then throws itself
const LUNGE_REACH: float = 0.7       ## how far a body without an attack clip throws itself

# Cached limb references for attack animations (humanoid models only)
var _left_arm: Node3D = null
var _right_arm: Node3D = null
var _left_forearm: Node3D = null
var _right_forearm: Node3D = null
var _left_hand: Node3D = null
var _right_hand: Node3D = null
var _has_limbs: bool = false

# Torso and leg references for full-body attack animations
var _hip: Node3D = null
var _belly: Node3D = null
var _chest: Node3D = null
var _left_thigh: Node3D = null
var _right_thigh: Node3D = null
var _left_calf: Node3D = null
var _right_calf: Node3D = null
var _left_foot: Node3D = null
var _right_foot: Node3D = null


func setup(entity: CombatEntity) -> void:
	_entity = entity
	_was_down = entity.is_dead

	# Build CSG model
	if entity.is_player and entity.character_data:
		_model = CSGCharacterFactory.create_from_character(entity.character_data)
	elif not entity.is_player and entity.enemy_data:
		_model = CSGCharacterFactory.create_from_enemy(entity.enemy_data)
	else:
		_model = CSGCharacterFactory.create_humanoid(Constants.CHARACTER_DEFAULT_COLOR)

	add_child(_model)
	var copies: Dictionary = {}
	_own_materials(_model, copies)
	_own_copies.assign(copies.values())

	# Remove floating name label (not needed in battle — turn order shows portraits)
	var name_label: Node = _model.find_child("NameLabel", false, false)
	if name_label:
		name_label.queue_free()

	# Face units toward opponents along the X axis.
	# Models face +Z by default; rotate to face ±X for side-view layout.
	if entity.is_player:
		_model.rotation.y = PI / 2.0   # Face +X (toward enemies)
	else:
		_model.rotation.y = -PI / 2.0  # Face -X (toward players)

	# Animated models use their own AnimationPlayer for idle; CSG/voxel use ModelAnimator
	if _model.has_method("play"):
		_model.play("idle")
	else:
		_animator = ModelAnimator.new()
		add_child(_animator)
		_animator.setup(_model)

	# Cache all body part references for full-body attack animations
	_hip = _find_part(_model, "Hip")
	if _hip:
		# 16-part skeleton — find parts in hierarchy
		_belly = _find_part(_hip, "Belly")
		_chest = _find_part(_hip, "Chest")
		var chest_or_model: Node3D = _chest if _chest else _model
		_left_arm = _find_part(chest_or_model, "LeftArm")
		_right_arm = _find_part(chest_or_model, "RightArm")
		_left_thigh = _find_part(_hip, "LeftThigh")
		_right_thigh = _find_part(_hip, "RightThigh")
	else:
		# 10-part or flat hierarchy
		_left_arm = _find_part(_model, "LeftArm")
		_right_arm = _find_part(_model, "RightArm")

	_has_limbs = _left_arm != null and _right_arm != null
	if not _has_limbs:
		push_warning("BattleSprite: no limbs found for %s (L=%s R=%s)" % [
			entity.entity_name,
			str(_left_arm != null),
			str(_right_arm != null)])

	# Forearms and hands
	if _left_arm:
		_left_forearm = _find_part(_left_arm, "LeftForearm")
		_left_hand = _find_part(_left_arm, "LeftHand")
	if _right_arm:
		_right_forearm = _find_part(_right_arm, "RightForearm")
		_right_hand = _find_part(_right_arm, "RightHand")
	# Calves and feet
	if _left_thigh:
		_left_calf = _find_part(_left_thigh, "LeftLeg")
		_left_foot = _find_part(_left_thigh, "LeftFoot")
	if _right_thigh:
		_right_calf = _find_part(_right_thigh, "RightLeg")
		_right_foot = _find_part(_right_thigh, "RightFoot")

	# Build click detection area, on the body alone
	_build_click_area()

	if entity.is_player:
		HeroGear.show_items(_model, entity.grid_inventory)


func _find_part(parent: Node3D, part_name: String) -> Node3D:
	var node: Node = parent.get_node_or_null(part_name)
	if not node:
		node = parent.find_child(part_name, true, false)
	if node is Node3D:
		return node as Node3D
	return null


func _build_click_area() -> void:
	_click_area = Area3D.new()
	_click_area.name = "ClickArea"
	_click_area.input_ray_pickable = true
	add_child(_click_area)

	# Fit a capsule to the model's actual height
	var col_shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	var model_height: float = _get_model_height()
	capsule.height = model_height
	capsule.radius = model_height * 0.15  # Proportional width (~30% of height as diameter)
	col_shape.shape = capsule
	col_shape.position = Vector3(0, model_height * 0.5, 0)
	_click_area.add_child(col_shape)

	_click_area.input_event.connect(_on_area_input_event)
	_click_area.mouse_entered.connect(_on_area_mouse_entered)
	_click_area.mouse_exited.connect(_on_area_mouse_exited)

	# Debug: visualize hitbox
	if DisplayManager.debug_mode:
		_add_debug_hitbox_visual()


func _get_model_height() -> float:
	## Returns the model's height by scanning Y extents of all body meshes.
	if not _model:
		return 1.6
	var y_values := PackedFloat32Array()
	_collect_y_extents(_model, Transform3D.IDENTITY, y_values)
	if y_values.is_empty():
		return 1.6
	var min_y: float = y_values[0]
	var max_y: float = y_values[0]
	for i in range(1, y_values.size()):
		if y_values[i] < min_y:
			min_y = y_values[i]
		if y_values[i] > max_y:
			max_y = y_values[i]
	return maxf(max_y - min_y, 0.5)


func _collect_y_extents(node: Node, parent_xform: Transform3D, y_values: PackedFloat32Array) -> void:
	if node.name in ["WeaponAttach", "WeaponAttachment", "Weapon", "NameLabel"]:
		return
	var xform: Transform3D = parent_xform
	if node is Node3D:
		xform = parent_xform * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh:
			var aabb: AABB = mi.mesh.get_aabb()
			y_values.append((xform * Vector3(0, aabb.position.y, 0)).y)
			y_values.append((xform * Vector3(0, aabb.position.y + aabb.size.y, 0)).y)
	for i in range(node.get_child_count()):
		_collect_y_extents(node.get_child(i), xform, y_values)


func _on_area_input_event(_camera: Node, event: InputEvent, _event_position: Vector3, _normal: Vector3, _shape_idx: int) -> void:
	if _entity and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit(_entity)


func _on_area_mouse_entered() -> void:
	if _entity:
		mouse_entered_sprite.emit(_entity)


func _on_area_mouse_exited() -> void:
	if _entity:
		mouse_exited_sprite.emit(_entity)


func _add_debug_hitbox_visual() -> void:
	## Adds a translucent wireframe mesh showing the hitbox shape.
	if not _click_area:
		return
	for i in range(_click_area.get_child_count()):
		var col: CollisionShape3D = _click_area.get_child(i) as CollisionShape3D
		if not col or not col.shape:
			continue
		var debug_mesh := MeshInstance3D.new()
		debug_mesh.name = "DebugHitbox"
		if col.shape is ConvexPolygonShape3D:
			var convex: ConvexPolygonShape3D = col.shape as ConvexPolygonShape3D
			var array_mesh := ArrayMesh.new()
			var points: PackedVector3Array = convex.points
			# Build wireframe from convex hull points
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_LINES)
			for pi in range(points.size()):
				for pj in range(pi + 1, points.size()):
					if points[pi].distance_to(points[pj]) < 2.0:
						st.add_vertex(points[pi])
						st.add_vertex(points[pj])
			array_mesh = st.commit()
			debug_mesh.mesh = array_mesh
		elif col.shape is CapsuleShape3D:
			var capsule: CapsuleShape3D = col.shape as CapsuleShape3D
			var caps_mesh := CapsuleMesh.new()
			caps_mesh.radius = capsule.radius
			caps_mesh.height = capsule.height
			debug_mesh.mesh = caps_mesh
			debug_mesh.position = col.position
		else:
			continue
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0, 1, 0, 0.3)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.no_depth_test = true
		debug_mesh.material_override = mat
		_click_area.add_child(debug_mesh)


func set_outline(active: bool) -> void:
	## Highlight the model with a glow effect (kept faint: close target shots
	## would otherwise burn the model to white).
	if active:
		_set_emission(Color(1.0, 0.84, 0.0), 0.12)
	else:
		_set_emission(Color.BLACK, 0.0)


# === Material Helpers ===

func _own_materials(node: Node, copies: Dictionary) -> void:
	## Gives this fighter its own copy of the materials of its model: a glb shares them
	## between all its instances, so a flash or a fade would show on the whole species.
	var mesh_node: MeshInstance3D = node as MeshInstance3D
	if mesh_node and mesh_node.material_override:
		mesh_node.material_override = _copy_material(mesh_node.material_override, copies)
	elif mesh_node and mesh_node.mesh:
		for i in range(mesh_node.mesh.get_surface_count()):
			var shared: Material = mesh_node.get_active_material(i)
			if shared:
				mesh_node.set_surface_override_material(i, _copy_material(shared, copies))
	for i in range(node.get_child_count()):
		_own_materials(node.get_child(i), copies)


static func _copy_material(shared: Material, copies: Dictionary) -> Material:
	if not copies.has(shared):
		copies[shared] = shared.duplicate()
	return copies[shared]


func _get_all_materials() -> Array[Material]:
	## Collects the main material of every part of the model tree.
	## Recursively handles nested structures (hands inside arms, feet inside legs).
	var mats: Array[Material] = []
	if not _model:
		return mats
	_collect_materials_recursive(_model, mats)
	return mats


func _collect_materials_recursive(node: Node, mats: Array[Material]) -> void:
	for child in node.get_children():
		var mat: Material = _get_node_material(child)
		if mat:
			mats.append(mat)
		if child.get_child_count() > 0:
			_collect_materials_recursive(child, mats)


func _set_emission(color: Color, energy: float) -> void:
	for mat: Material in _get_all_materials():
		VoxelSurfaces.set_glow(mat, color, energy)


func _set_fade(gone: float) -> void:
	for mat: Material in _own_copies:
		VoxelSurfaces.set_fade(mat, gone)


static func _get_node_material(node: Node) -> Material:
	if node is CSGShape3D:
		return node.material
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh and mi.mesh.get_surface_count() > 0:
			return mi.get_active_material(0)
	return null


# === Awaitable Animations ===

func play_attack_animation(is_weapon_swung: bool = true) -> void:
	## Weapon-type-specific attack animation, silent when no weapon is swung.
	_stance = Stance.NEUTRAL
	## Animated 3D models use skeletal animations; CSG/voxel use tween-based limb animations.
	if _model.has_method("play"):
		var anim_type: AttackAnimType = _determine_attack_anim()
		var anim_name: String = "attack_sword"
		match anim_type:
			AttackAnimType.SLASH:
				anim_name = "sword_regular_combo"
			AttackAnimType.BASH:
				anim_name = "sword_heavy_a"
			AttackAnimType.SHOOT:
				anim_name = "bow_shoot"
			AttackAnimType.CAST:
				anim_name = "spell_cast"
		_model.play(anim_name, 0.1)
		# Lunge forward during the attack
		var lunge_dir: float = 1.0 if _entity.is_player else -1.0
		var base_x: float = position.x
		var tween := create_tween()
		tween.tween_property(self, "position:x", base_x + lunge_dir * 0.5, 0.15)
		tween.tween_interval(0.4)
		tween.tween_property(self, "position:x", base_x, 0.2)
		tween.tween_callback(func() -> void:
			_model.play("idle", 0.3)
			animation_finished.emit()
		)
		return

	var anim_type: AttackAnimType = _determine_attack_anim()
	var clip: String = _pose_clip_for(anim_type)
	if _play_action_clip(clip, "release" if clip == "cast" else ""):
		if clip != "cast" and is_weapon_swung:
			strike_started.emit(_hit_time(_rig_clip(clip)))
		return
	var lunge_dir: float = 1.0 if _entity.is_player else -1.0
	match anim_type:
		AttackAnimType.SLASH:
			_play_slash_anim(lunge_dir)
		AttackAnimType.BASH:
			_play_bash_anim(lunge_dir)
		AttackAnimType.SHOOT:
			_play_shoot_anim(lunge_dir)
		AttackAnimType.CAST:
			_play_cast_anim()
		_:
			_play_lunge_anim(lunge_dir)


func _pose_clip_for(anim_type: AttackAnimType) -> String:
	## Clip (data/animations/) for an attack played from one's place, or "" to keep the tweens.
	match anim_type:
		AttackAnimType.SLASH, AttackAnimType.LUNGE:
			return SLASH_CLIPS[0]
		AttackAnimType.BASH:
			return HEAVY_CLIP
		AttackAnimType.CAST:
			return "cast"
	return ""


func _strike_clip(strike: int) -> String:
	## Clip of a blow at the target, the first one is 0. The first weapon of the
	## backpack decides; a bow or a staff strikes like a sword.
	if _determine_attack_anim() == AttackAnimType.BASH:
		return HEAVY_CLIP
	return SLASH_CLIPS[strike % SLASH_CLIPS.size()]


func _play_action_clip(clip_name: String, done_event: String = "") -> bool:
	## Plays a clip, then emits animation_finished: at its event `done_event` when given (the
	## clip goes on), else at its end. False when the model has no such clip.
	if not _play_clip(clip_name):
		return false
	_action_waited = true
	_done_event = done_event
	return true


func _play_clip(clip_name: String, blend: float = ACTION_BLEND, from: float = 0.0) -> bool:
	## Plays a clip from the current pose, telling no one. False when the model has none.
	var clip: String = _rig_clip(clip_name)
	if clip.is_empty():
		return false
	_take_pose()
	_end_action()
	return _pose_player.play(clip, blend, from)


func _end_action() -> void:
	## Whoever waits for the action playing is told, even when another clip replaces it.
	if _action_waited:
		_action_waited = false
		animation_finished.emit()


func _on_clip_event(event_name: String) -> void:
	if event_name == "hit" and _rushing:
		attack_hit.emit()
	elif _action_waited and event_name == _done_event:
		_end_action()


func _on_clip_finished() -> void:
	if _rushing:
		return  # rush_attack carries on
	if not _ko_posed and not _entity.is_dead:  # else the body stays on the ground
		_resume_animator()
	_end_action()


func can_rush_attack() -> bool:
	## True when this sprite can run to its target and strike: every rigid-part model.
	return _model != null and not _model.has_method("play")


func is_rushing() -> bool:
	return _rushing


func stop_striking() -> void:
	## The strike being played is the last one (the target is down).
	_strikes_left = 0


func rush_attack(target: Node3D, strikes: int = 1) -> void:
	## Runs to the target, strikes (emits attack_hit on each blow), runs back, then emits
	## animation_finished. Not awaitable: connect to the signals.
	_stance = Stance.NEUTRAL
	_rushing = true
	_strikes_left = strikes
	_take_pose()
	_end_action()
	var home: Vector3 = global_position
	var home_yaw: float = _model.rotation.y
	var to_target: Vector3 = target.global_position - home
	to_target.y = 0.0
	var dist: float = to_target.length()
	var dir: Vector3 = to_target / maxf(dist, 0.001)
	var strike_pos: Vector3 = home + dir * maxf(dist - RUSH_STOP_DISTANCE, 0.0)
	# The model front is +Z; its yaw is relative to this node, which is turned with the arena.
	var yaw_to: float = atan2(dir.x, dir.z) - global_rotation.y

	await _run_to(strike_pos, yaw_to, Tween.EASE_IN)
	rush_arrived.emit()
	var strike: int = 0
	while _strikes_left > 0:
		_strikes_left -= 1
		await _strike(strike)
		strike += 1
	if _entity.is_dead and not _entity.is_player:
		_rushing = false  # struck down by a counter: it stays there
		animation_finished.emit()
		return
	rush_returning.emit()
	await _run_to(home, yaw_to + PI, Tween.EASE_OUT)
	_stop_running()
	var tween := create_tween()
	tween.tween_property(_model, "rotation:y", _closest_angle(_model.rotation.y, home_yaw), 0.25)
	await tween.finished
	_model.rotation.y = home_yaw
	_rushing = false
	animation_finished.emit()


func _run_to(destination: Vector3, yaw: float, ease_type: Tween.EaseType) -> void:
	## Turns and runs: the run clip of the rig, else the walk cycle of ModelAnimator.
	var clip: String = _rig_clip("run")
	if clip.is_empty():
		_resume_animator()
		set_walking(true)
	else:
		_pose_player.play(clip, 0.15)
	var run_time: float = maxf(global_position.distance_to(destination) / RUSH_SPEED, 0.25)
	var tween := create_tween()
	tween.tween_property(_model, "rotation:y", _closest_angle(_model.rotation.y, yaw), RUSH_TURN_TIME)
	tween.parallel().tween_property(self, "global_position", destination, run_time) \
		.set_trans(Tween.TRANS_SINE).set_ease(ease_type)
	for i in range(int(run_time / RUN_STEP_TIME)):
		tween.parallel().tween_callback(stepped.emit).set_delay((i + 0.5) * RUN_STEP_TIME)
	await tween.finished


func _stop_running() -> void:
	set_walking(false)
	if _pose_player.is_playing():
		_leave_clip()
	else:
		_resume_animator()


func _strike(strike: int) -> void:
	## One blow; attack_hit is emitted when it lands.
	var clip: String = _rig_clip(_strike_clip(strike))
	if clip.is_empty():
		await _strike_with_body()
		return
	_pose_player.play(clip, ACTION_BLEND)
	strike_started.emit(_hit_time(clip))
	await _pose_player.finished


## Seconds from the start of a clip to its blow.
static func _hit_time(clip: String) -> float:
	var events: Dictionary = PoseAnimPlayer.load_clip(clip).get("events", {})
	return float(events.get("hit", 0.0))


func _strike_with_body() -> void:
	## Creatures without an attack clip draw back, then throw themselves at the target.
	_pause_animator()
	strike_started.emit(DRAW_BACK_TIME + THROW_TIME)
	var rest: Vector3 = _model.position
	var forward: Vector3 = _model.basis.z.normalized()
	var tween := create_tween().set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_model, "position", rest - forward * 0.25, DRAW_BACK_TIME).set_ease(Tween.EASE_OUT)
	tween.tween_property(_model, "position", rest + forward * LUNGE_REACH, THROW_TIME).set_ease(Tween.EASE_IN)
	tween.tween_callback(attack_hit.emit)
	tween.tween_interval(0.12)
	tween.tween_property(_model, "position", rest, 0.3).set_ease(Tween.EASE_OUT)
	await tween.finished


func _rig_clip(clip_name: String) -> String:
	## The clip this rig plays for a humanoid clip name, or "" when it has none.
	if _model == null or clip_name.is_empty() or not _model.has_meta("pose_rig"):
		return ""
	var clip: String = PoseAnimPlayer.rig_clip(_model, clip_name)
	return clip if not clip.is_empty() and PoseAnimPlayer.has_clip(clip) else ""


static func _closest_angle(from: float, to: float) -> float:
	## `to` shifted by whole turns so the rotation from `from` is the short way round.
	return from + wrapf(to - from, -PI, PI)


func play_hurt_animation() -> void:
	## Flash red emission, shake, and play hit animation if available.
	_set_emission(Color(1.0, 0.3, 0.3), 0.5)

	# Play the hit animation if the model has one; a fighter running or falling carries on
	if _model.has_method("play"):
		_model.play("hit", 0.1)
	elif not _rushing and not _entity.is_dead:
		_stance = Stance.NEUTRAL
		_play_clip("hurt")

	var tween := create_tween()
	var base_x: float = position.x
	tween.tween_property(self, "position:x", base_x + 0.2, 0.05)
	tween.tween_property(self, "position:x", base_x - 0.2, 0.05)
	tween.tween_property(self, "position:x", base_x + 0.1, 0.05)
	tween.tween_property(self, "position:x", base_x, 0.05)
	tween.tween_callback(func() -> void:
		_set_emission(Color.BLACK, 0.0)
		# Return to idle after hit
		if _model.has_method("play"):
			_model.play("idle", 0.3)
		animation_finished.emit()
	)


var _ko_posed: bool = false


func is_ko_posed() -> bool:
	return _ko_posed


## Lays a KO'd party member on the ground, fully visible and targetable, so that
## single-target heals can revive them. Unlike play_death_animation there is no sink/fade:
## the body stays on the field.
func show_ko_pose() -> void:
	if _ko_posed or not _model:
		return
	_ko_posed = true
	while _rushing:
		await animation_finished  # struck down by a counter: falls once back in place
	if not _ko_posed:
		return
	_stance = Stance.NEUTRAL
	var fallen: bool = _play_clip("death", 0.0, PoseAnimPlayer.clip_length("death")) if _was_down \
			else _play_clip("death")
	if not fallen:
		_model.rotation_degrees.z += 90.0
		_model.position.y += 0.3


## Reverses show_ko_pose when the character is revived mid-battle.
func stand_up() -> void:
	if not _ko_posed or not _model:
		return
	_ko_posed = false
	_was_down = false
	if _rushing or _play_clip("stand_up", STAND_UP_BLEND):
		return
	_model.rotation_degrees.z -= 90.0
	_model.position.y -= 0.3
	if _model.has_method("play"):
		_model.play("idle", 0.3)


func play_death_animation() -> void:
	## Play death animation, then sink and fade out.
	while _rushing:
		await animation_finished  # struck down by a counter: the blow ends first
	var fall_time: float = 0.0  # a creature without a clip does not fall
	if _model.has_method("play"):
		_model.play("death", 0.1)
		fall_time = 0.8
	else:
		_stance = Stance.NEUTRAL
		if _play_clip("death"):
			fall_time = FALL_TIME
		else:
			_pause_animator()

	var tween := create_tween()
	# The body falls first, then sinks and fades. A delay and not an interval, which would
	# run at the same time as the first parallel tweens.
	tween.set_parallel(true)
	tween.tween_property(self, "position:y", position.y - 0.5, 0.5).set_delay(fall_time)
	tween.tween_method(_set_fade, 0.0, 1.0, 0.5).set_delay(fall_time)
	tween.chain().tween_callback(func() -> void: animation_finished.emit())


func play_cast_animation() -> void:
	## Dedicated cast animation for skills that use magic.
	_stance = Stance.NEUTRAL
	if _model.has_method("play"):
		_model.play("spell_cast", 0.1)
		var tween := create_tween()
		_set_emission(Color(0.4, 0.6, 1.0), 0.3)
		tween.tween_interval(0.6)
		tween.tween_callback(func() -> void:
			_set_emission(Color.BLACK, 0.0)
			_model.play("idle", 0.3)
			animation_finished.emit()
		)
		return
	if _play_action_clip("cast", "release"):
		return
	if _has_limbs:
		_play_cast_anim()
	else:
		_play_cast_no_limbs()


func play_idle_animation() -> void:
	if _model.has_method("play"):
		_model.play("idle", 0.3)
	animation_finished.emit()


func set_walking(walking: bool) -> void:
	## Enable or disable the walk cycle animation.
	if _animator:
		_animator.set_walking(walking)


# === Attack Animation Helpers ===

func _determine_attack_anim() -> AttackAnimType:
	if not _has_limbs:
		return AttackAnimType.LUNGE

	if _entity.is_player and _entity.grid_inventory:
		var placed_items: Array = _entity.grid_inventory.get_all_placed_items()
		for i in range(placed_items.size()):
			var placed: GridInventory.PlacedItem = placed_items[i]
			if placed.item_data.item_type == Enums.ItemType.ACTIVE_TOOL:
				match placed.item_data.category:
					Enums.EquipmentCategory.SWORD, \
					Enums.EquipmentCategory.AXE, \
					Enums.EquipmentCategory.DAGGER:
						return AttackAnimType.SLASH
					Enums.EquipmentCategory.MACE, \
					Enums.EquipmentCategory.SHIELD:
						return AttackAnimType.BASH
					Enums.EquipmentCategory.BOW:
						return AttackAnimType.SHOOT
					Enums.EquipmentCategory.STAFF:
						return AttackAnimType.CAST
		return AttackAnimType.LUNGE

	if not _entity.is_player and _entity.enemy_data:
		if _entity.enemy_data.damage_type == Enums.DamageType.MAGICAL:
			return AttackAnimType.CAST
		return AttackAnimType.LUNGE

	return AttackAnimType.LUNGE


func _take_pose() -> void:
	## The clips take the body over from the idle animation.
	if _posed:
		return
	var pose: Dictionary = _animator.get_beast_pose() if _animator else {}
	_pause_animator()
	_bind_pose_player()
	if not pose.is_empty():
		_pose_player.set_pose(pose)  # a beast goes on from the beat of its wings
	_posed = true


func _pause_animator() -> void:
	## Back to rest, but the elbows stay bent on the weapons: the next move starts from there.
	_stop_clip()
	if _animator:
		var elbows: Vector2 = _get_elbows()
		_animator.reset_pose()
		_set_elbows(elbows)
		_animator.set_process(false)


func _resume_animator() -> void:
	_posed = false
	if _animator:
		_animator.resume_hold()
		_animator.set_process(true)


func _bind_pose_player() -> void:
	## Binds on the rest pose, arms straight, then bends the elbows back: a clip blends from them.
	if _pose_player == null:
		_pose_player = PoseAnimPlayer.new()
		_pose_player.name = "PoseAnimPlayer"
		add_child(_pose_player)
		_pose_player.finished.connect(_on_clip_finished)
		_pose_player.event_fired.connect(_on_clip_event)
	var elbows: Vector2 = _get_elbows()
	_set_elbows(Vector2.ZERO)
	_pose_player.bind(_model)
	_pose_player.rest_forearm("LeftForearm", _model.get_meta(HeroGear.HOLD_LEFT, 0.0))
	_pose_player.rest_forearm("RightForearm", _model.get_meta(HeroGear.HOLD_RIGHT, 0.0))
	_set_elbows(elbows)


func _get_elbows() -> Vector2:
	## Bend of the elbows that hold something, 0 for an empty hand (x left, y right).
	return Vector2(
		_left_forearm.rotation.x if _left_forearm and _model.has_meta(HeroGear.HOLD_LEFT) else 0.0,
		_right_forearm.rotation.x if _right_forearm and _model.has_meta(HeroGear.HOLD_RIGHT) else 0.0)


func _set_elbows(angles: Vector2) -> void:
	if _left_forearm:
		_left_forearm.rotation.x = angles.x
	if _right_forearm:
		_right_forearm.rotation.x = angles.y


func _play_lunge_anim(lunge_dir: float) -> void:
	## Default lunge: punch with step forward.
	## rotation.x signs: negative = arm back, positive = arm forward (model-local space).
	_pause_animator()
	var base_x: float = position.x
	var base_y: float = position.y
	var tween := create_tween()

	if _has_limbs:
		# Wind-up — arm back, forearm curls
		tween.set_parallel(true)
		tween.tween_property(_right_arm, "rotation:x", -0.8, 0.20)
		if _right_forearm:
			tween.tween_property(_right_forearm, "rotation:x", 2.2, 0.20)
		if _chest:
			tween.tween_property(_chest, "rotation:y", -0.3, 0.20)
		tween.set_parallel(false)
		tween.tween_interval(0.3)
		# Punch — arm forward, forearm extends, chest twists opposite
		tween.set_parallel(true)
		tween.tween_property(_right_arm, "rotation:x", 1.0, 0.10)
		if _right_forearm:
			tween.tween_property(_right_forearm, "rotation:x", 0.0, 0.10)
		if _chest:
			tween.tween_property(_chest, "rotation:y", 0.2, 0.10)
		tween.set_parallel(false)
		tween.tween_interval(0.15)
		# Return
		tween.set_parallel(true)
		_tween_reset_all(tween, 0.15)
		tween.set_parallel(false)
	else:
		# No limbs — hop-lunge
		tween.set_parallel(true)
		tween.tween_property(self, "position:x", base_x + lunge_dir * 1.2, 0.15)
		tween.tween_property(self, "position:y", base_y + 0.15, 0.08)
		tween.set_parallel(false)
		tween.set_parallel(true)
		tween.tween_property(self, "position:x", base_x, 0.18)
		tween.tween_property(self, "position:y", base_y, 0.18)
		tween.set_parallel(false)

	tween.tween_callback(func() -> void:
		_resume_animator()
		animation_finished.emit()
	)


func _play_slash_anim(_lunge_dir: float) -> void:
	## Slash: wind-up, hold, return. Same as confirmed working test.
	_pause_animator()
	var tween := create_tween()

	# Wind-up — arm back, forearm curls (confirmed working)
	tween.set_parallel(true)
	tween.tween_property(_right_arm, "rotation:x", -0.8, 0.20)
	if _right_forearm:
		tween.tween_property(_right_forearm, "rotation:x", 2.2, 0.20)
	if _chest:
		tween.tween_property(_chest, "rotation:y", -0.3, 0.20)
	tween.set_parallel(false)

	# Hold so pose is visible
	tween.tween_interval(0.3)

	# Punch — arm forward, forearm extends, chest twists opposite
	tween.set_parallel(true)
	tween.tween_property(_right_arm, "rotation:x", 1.0, 0.10)
	if _right_forearm:
		tween.tween_property(_right_forearm, "rotation:x", 0.0, 0.10)
	if _chest:
		tween.tween_property(_chest, "rotation:y", 0.2, 0.10)
	tween.set_parallel(false)
	tween.tween_interval(0.15)

	# Return
	tween.set_parallel(true)
	_tween_reset_all(tween, 0.15)
	tween.set_parallel(false)

	tween.tween_callback(func() -> void:
		_resume_animator()
		animation_finished.emit()
	)


func _play_bash_anim(_lunge_dir: float) -> void:
	## Bash: same test as all others for now.
	_pause_animator()
	var tween := create_tween()

	tween.set_parallel(true)
	tween.tween_property(_right_arm, "rotation:x", -0.8, 0.20)
	if _right_forearm:
		tween.tween_property(_right_forearm, "rotation:x", 2.2, 0.20)
	if _chest:
		tween.tween_property(_chest, "rotation:y", -0.3, 0.20)
	tween.set_parallel(false)
	tween.tween_interval(0.3)
	# Punch — arm forward, forearm extends, chest twists opposite
	tween.set_parallel(true)
	tween.tween_property(_right_arm, "rotation:x", 1.0, 0.10)
	if _right_forearm:
		tween.tween_property(_right_forearm, "rotation:x", 0.0, 0.10)
	if _chest:
		tween.tween_property(_chest, "rotation:y", 0.2, 0.10)
	tween.set_parallel(false)
	tween.tween_interval(0.15)
	tween.set_parallel(true)
	_tween_reset_all(tween, 0.15)
	tween.set_parallel(false)

	tween.tween_callback(func() -> void:
		_resume_animator()
		animation_finished.emit()
	)


func _play_shoot_anim(_lunge_dir: float) -> void:
	## Shoot: same test as all others for now.
	_pause_animator()
	var tween := create_tween()

	tween.set_parallel(true)
	tween.tween_property(_right_arm, "rotation:x", -0.8, 0.20)
	if _right_forearm:
		tween.tween_property(_right_forearm, "rotation:x", 2.2, 0.20)
	if _chest:
		tween.tween_property(_chest, "rotation:y", -0.3, 0.20)
	tween.set_parallel(false)
	tween.tween_interval(0.3)
	# Punch — arm forward, forearm extends, chest twists opposite
	tween.set_parallel(true)
	tween.tween_property(_right_arm, "rotation:x", 1.0, 0.10)
	if _right_forearm:
		tween.tween_property(_right_forearm, "rotation:x", 0.0, 0.10)
	if _chest:
		tween.tween_property(_chest, "rotation:y", 0.2, 0.10)
	tween.set_parallel(false)
	tween.tween_interval(0.15)
	tween.set_parallel(true)
	_tween_reset_all(tween, 0.15)
	tween.set_parallel(false)

	tween.tween_callback(func() -> void:
		_resume_animator()
		animation_finished.emit()
	)


func _play_cast_anim() -> void:
	## Cast: same test as all others for now.
	_pause_animator()
	var tween := create_tween()

	tween.set_parallel(true)
	tween.tween_property(_right_arm, "rotation:x", -0.8, 0.20)
	if _right_forearm:
		tween.tween_property(_right_forearm, "rotation:x", 2.2, 0.20)
	if _chest:
		tween.tween_property(_chest, "rotation:y", -0.3, 0.20)
	tween.set_parallel(false)
	tween.tween_interval(0.3)
	# Punch — arm forward, forearm extends, chest twists opposite
	tween.set_parallel(true)
	tween.tween_property(_right_arm, "rotation:x", 1.0, 0.10)
	if _right_forearm:
		tween.tween_property(_right_forearm, "rotation:x", 0.0, 0.10)
	if _chest:
		tween.tween_property(_chest, "rotation:y", 0.2, 0.10)
	tween.set_parallel(false)
	tween.tween_interval(0.15)
	tween.set_parallel(true)
	_tween_reset_all(tween, 0.15)
	tween.set_parallel(false)

	tween.tween_callback(func() -> void:
		_resume_animator()
		animation_finished.emit()
	)


func _tween_reset_all(tween: Tween, duration: float) -> void:
	## Tween all cached body parts back to rotation zero. Must be called inside
	## a parallel tween block — caller handles set_parallel(true/false).
	if _right_arm:
		tween.tween_property(_right_arm, "rotation:x", 0.0, duration)
	if _left_arm:
		tween.tween_property(_left_arm, "rotation:x", 0.0, duration)
	if _right_forearm:
		tween.tween_property(_right_forearm, "rotation:x", 0.0, duration)
	if _left_forearm:
		tween.tween_property(_left_forearm, "rotation:x", 0.0, duration)
	if _right_hand:
		tween.tween_property(_right_hand, "rotation:x", 0.0, duration)
	if _left_hand:
		tween.tween_property(_left_hand, "rotation:x", 0.0, duration)
	if _chest:
		tween.tween_property(_chest, "rotation:x", 0.0, duration)
		tween.tween_property(_chest, "rotation:y", 0.0, duration)
	if _belly:
		tween.tween_property(_belly, "rotation:x", 0.0, duration)
	if _left_thigh:
		tween.tween_property(_left_thigh, "rotation:x", 0.0, duration)
	if _right_thigh:
		tween.tween_property(_right_thigh, "rotation:x", 0.0, duration)
	if _left_calf:
		tween.tween_property(_left_calf, "rotation:x", 0.0, duration)
	if _right_calf:
		tween.tween_property(_right_calf, "rotation:x", 0.0, duration)
	if _left_foot:
		tween.tween_property(_left_foot, "rotation:x", 0.0, duration)
	if _right_foot:
		tween.tween_property(_right_foot, "rotation:x", 0.0, duration)


func _play_cast_no_limbs() -> void:
	## Non-humanoid cast: squash/stretch pulse with glow build and flash.
	_pause_animator()
	var base_y: float = position.y
	var base_scale: Vector3 = _model.scale if _model else Vector3.ONE
	var tween := create_tween()

	# Channel: squash down + dim glow
	tween.tween_callback(func() -> void: _set_emission(Color(0.4, 0.6, 1.0), 0.3))
	tween.set_parallel(true)
	tween.tween_property(self, "position:y", base_y - 0.08, 0.15)
	if _model:
		tween.tween_property(_model, "scale:y", base_scale.y * 0.8, 0.15)
		tween.tween_property(_model, "scale:x", base_scale.x * 1.15, 0.15)
	tween.set_parallel(false)
	tween.tween_callback(func() -> void: _set_emission(Color(0.5, 0.7, 1.0), 0.6))
	tween.tween_interval(0.08)

	# Release: stretch up + bright flash
	tween.tween_callback(func() -> void: _set_emission(Color(0.7, 0.85, 1.0), 1.2))
	tween.set_parallel(true)
	tween.tween_property(self, "position:y", base_y + 0.15, 0.1).set_ease(Tween.EASE_IN)
	if _model:
		tween.tween_property(_model, "scale:y", base_scale.y * 1.2, 0.1).set_ease(Tween.EASE_IN)
		tween.tween_property(_model, "scale:x", base_scale.x * 0.85, 0.1).set_ease(Tween.EASE_IN)
	tween.set_parallel(false)

	# Settle: return to rest
	tween.tween_callback(func() -> void: _set_emission(Color(0.4, 0.6, 1.0), 0.3))
	tween.set_parallel(true)
	tween.tween_property(self, "position:y", base_y, 0.15)
	if _model:
		tween.tween_property(_model, "scale", base_scale, 0.15)
	tween.set_parallel(false)

	tween.tween_callback(func() -> void:
		_set_emission(Color.BLACK, 0.0)
		_resume_animator()
		animation_finished.emit()
	)


func play_defend_animation() -> void:
	## Guard pose animation.
	_stance = Stance.NEUTRAL
	if _model.has_method("play"):
		_model.play("sword_block", 0.1)
		_set_emission(Color(0.4, 0.6, 1.0), 0.4)
		var tween := create_tween()
		tween.tween_interval(0.5)
		tween.tween_callback(func() -> void:
			_set_emission(Color.BLACK, 0.0)
			_model.play("idle", 0.3)
			animation_finished.emit()
		)
		return
	if _play_action_clip("defend"):
		_set_emission(Color(0.4, 0.6, 1.0), 0.5)
		return

	_pause_animator()
	var tween := create_tween()

	if _has_limbs:
		# Blue glow guard stance (body part animations TBD)
		tween.tween_callback(func() -> void: _set_emission(Color(0.4, 0.6, 1.0), 0.5))
		tween.tween_interval(0.12)
	else:
		# Squash down + blue glow
		tween.tween_callback(func() -> void: _set_emission(Color(0.4, 0.6, 1.0), 0.5))
		if _model:
			tween.set_parallel(true)
			tween.tween_property(_model, "scale:y", _model.scale.y * 0.85, 0.1)
			tween.tween_property(_model, "scale:x", _model.scale.x * 1.1, 0.1)
			tween.set_parallel(false)
			tween.tween_property(_model, "scale", _model.scale, 0.15)

	tween.tween_callback(func() -> void:
		_set_emission(Color(0.3, 0.5, 1.0), 0.3)
		_resume_animator()
		animation_finished.emit()
	)


func set_stance(stance: Stance) -> void:
	## Hold a ready pose. Rigged models loop a stance animation, pose-rig models loop a
	## stance clip, other models stay as they are.
	if stance == _stance:
		return
	_stance = stance
	DebugLogger.log_info("Stance: %s -> %s" % [_entity.entity_name, Stance.keys()[stance]], "BattleAnim")
	if _model.has_method("play"):
		_model.play(STANCE_ANIMS.get(stance, "idle"), STANCE_BLEND)
		return
	if not _model.has_meta("pose_rig"):
		return
	if stance == Stance.NEUTRAL:
		_leave_clip()
		return
	var clip: String = PoseAnimPlayer.rig_clip(_model, STANCE_CLIPS.get(stance, ""))
	if clip.is_empty():
		_leave_clip()  # no ready pose for this rig: back to rest
		return
	if not PoseAnimPlayer.has_clip(clip):
		return
	_take_pose()
	_end_action()
	_pose_player.play(clip, STANCE_BLEND)


func get_stance() -> Stance:
	return _stance


func _leave_clip() -> void:
	if _posed:
		_stop_clip()
		_resume_animator()


func _stop_clip() -> void:
	## Back to rest from a clip; the elbows stay as they are.
	if not _posed:
		return
	_posed = false
	var elbows: Vector2 = _get_elbows()
	_pose_player.stop(true)
	_set_elbows(elbows)


func show_defend_indicator(active: bool) -> void:
	## Persistent blue emission glow while entity is defending.
	if active:
		_set_emission(Color(0.3, 0.5, 1.0), 0.3)
	else:
		_set_emission(Color.BLACK, 0.0)


func set_highlight(active: bool) -> void:
	## Marks a valid target while choosing one. Kept faint: close target shots
	## would otherwise burn the model to white.
	if active:
		_set_emission(Color(1, 1, 1), 0.1)
	else:
		_set_emission(Color.BLACK, 0.0)


func get_global_center() -> Vector3:
	return global_position + Vector3(0, 1.0, 0)
