class_name AttackCinematic
extends Node
## Cinematic camera for a melee rush (BattleSprite.rush_attack): chases the attacker
## over the shoulder, cuts to a side shot framing attacker and target for the blow,
## freezes a few frames and shakes on the hit, then follows the attacker back.
## The battle's own camera moves resume once `stop()` is called.

const CHASE_BACK: float = 2.8
const CHASE_SIDE: float = 1.4
const CHASE_UP: float = 1.7
const IMPACT_SIDE: float = 4.0
const IMPACT_BACK: float = 0.6
const IMPACT_UP: float = 1.5
const RUSH_FOV: float = 50.0
const FOLLOW_RATE: float = 7.0       ## camera smoothing (1/s)
const HITSTOP_TIME: float = 0.09     ## real seconds of near-freeze on the hit
const HITSTOP_SCALE: float = 0.05
const SHAKE_TIME: float = 0.22
const SHAKE_AMOUNT: float = 0.07
const BLOCK_RADIUS: float = 1.5     ## a combatant this close to the line of sight blocks the shot

enum Phase { CHASE, IMPACT, RETURN }

var _camera: Camera3D = null
var _attacker: Node3D = null
var _target: Node3D = null
var _phase: Phase = Phase.CHASE
var _dir: Vector3 = Vector3.FORWARD
var _side: Vector3 = Vector3.RIGHT
var _look: Vector3 = Vector3.ZERO
var _shake_left: float = 0.0
var _impact_off: Vector3 = Vector3.ZERO  ## camera offset from the attacker-target midpoint


func start(camera: Camera3D, attacker: Node3D, target: Node3D, others: Array = []) -> void:
	## `others`: the other combatants' nodes, kept out of the impact shot.
	_camera = camera
	_attacker = attacker
	_target = target
	_dir = target.global_position - attacker.global_position
	_dir.y = 0.0
	_dir = _dir.normalized()
	_side = _dir.cross(Vector3.UP).normalized()
	# film the blow from the side where no other combatant stands in front of the lens;
	# on a tie, stay on the side the camera is already on
	if (camera.global_position - attacker.global_position).dot(_side) < 0.0:
		_side = -_side
	_impact_off = _pick_impact_offset(attacker.global_position, target.global_position, others)
	# the chase and the way back stay on the side of the blow: going round would cut through the fighters
	if _impact_off.dot(_side) < 0.0:
		_side = -_side
	_look = camera.global_position - camera.global_transform.basis.z * 5.0
	_phase = Phase.CHASE
	if attacker.has_signal("rush_arrived"):
		attacker.connect("rush_arrived", func() -> void: _phase = Phase.IMPACT, CONNECT_ONE_SHOT)
	if attacker.has_signal("rush_returning"):
		attacker.connect("rush_returning", func() -> void: _phase = Phase.RETURN, CONNECT_ONE_SHOT)
	if attacker.has_signal("attack_hit"):
		attacker.connect("attack_hit", _on_hit, CONNECT_ONE_SHOT)
	set_process(true)


func _pick_impact_offset(att: Vector3, tgt: Vector3, others: Array) -> Vector3:
	## Side shot of the blow: tries both sides at several angles and keeps the first one
	## (closest to square-on, camera's current side first) with nobody else between the
	## lens and the two fighters.
	var mid: Vector3 = (att + tgt) * 0.5
	var best: Vector3 = Vector3.ZERO
	var best_score: int = 1 << 20
	for deg in [0.0, 30.0, -30.0, 55.0, -55.0, 75.0, -75.0]:
		for sgn in [1.0, -1.0]:
			var side: Vector3 = (_side * sgn).rotated(Vector3.UP, deg_to_rad(deg))
			var off: Vector3 = side * IMPACT_SIDE - _dir * IMPACT_BACK + Vector3.UP * IMPACT_UP
			var cam: Vector3 = mid + off
			var score: int = _blockers(cam, att, others) + _blockers(cam, tgt, others)
			if score < best_score:
				best_score = score
				best = off
	return best


static func _blockers(from: Vector3, to: Vector3, others: Array) -> int:
	## How many of `others` stand within BLOCK_RADIUS of the segment from -> to (ground plane).
	var n: int = 0
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	for o in others:
		if not is_instance_valid(o):
			continue
		var p3: Vector3 = (o as Node3D).global_position
		var p := Vector2(p3.x, p3.z)
		var ab: Vector2 = b - a
		var t: float = clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		if p.distance_to(a + ab * t) < BLOCK_RADIUS:
			n += 1
	return n


func stop() -> void:
	set_process(false)
	Engine.time_scale = 1.0
	if _camera:
		_camera.fov = RUSH_FOV
	queue_free()


func _on_hit() -> void:
	_shake_left = SHAKE_TIME
	if _camera:
		_camera.fov = RUSH_FOV - 5.0
	Engine.time_scale = HITSTOP_SCALE
	await get_tree().create_timer(HITSTOP_TIME, true, false, true).timeout
	Engine.time_scale = 1.0


func _process(delta: float) -> void:
	if _camera == null or not is_instance_valid(_attacker):
		return
	var real_dt: float = delta / maxf(Engine.time_scale, 0.001)
	var a: Vector3 = _attacker.global_position
	var k: float = 1.0 - exp(-FOLLOW_RATE * real_dt)
	var goal: Vector3
	var look: Vector3
	match _phase:
		Phase.CHASE:
			goal = a - _dir * CHASE_BACK + _side * CHASE_SIDE + Vector3.UP * CHASE_UP
			look = a + _dir * 2.5 + Vector3.UP * 0.9
			_camera.fov = lerpf(_camera.fov, RUSH_FOV, k)
		Phase.IMPACT:
			var mid: Vector3 = (a + _target.global_position) * 0.5 if is_instance_valid(_target) else a
			goal = mid + _impact_off
			look = mid + Vector3.UP * 0.9
		_:
			goal = a + _side * (IMPACT_SIDE + 0.4) + _dir * 0.8 + Vector3.UP * 1.6
			look = a + Vector3.UP * 0.9
			_camera.fov = lerpf(_camera.fov, RUSH_FOV, 1.0 - exp(-4.0 * real_dt))
	if Engine.time_scale < 0.5:
		k = 0.0  # hitstop: the camera freezes with the action
	var pos: Vector3 = _camera.global_position.lerp(goal, k)
	_look = _look.lerp(look, k)
	if _shake_left > 0.0:
		_shake_left -= real_dt
		var amt: float = SHAKE_AMOUNT * clampf(_shake_left / SHAKE_TIME, 0.0, 1.0)
		pos += Vector3(randf_range(-amt, amt), randf_range(-amt, amt), randf_range(-amt, amt))
	_camera.global_position = pos
	_camera.look_at(_look)
