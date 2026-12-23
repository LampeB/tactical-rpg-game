extends RefCounted
## Third-person follow camera, shared by the dungeon world and the 3D hub
## (decision 2026-12-19-third-person-everywhere). The camera orbits a pivot
## at the leader's shoulders, DISTANCE behind, at the view's yaw (the body's
## rotation) and pitch (`look_pitch` on dungeon_player.gd), and is pulled in
## front of any wall between them. See docs/dungeon-world-system.md,
## "Third-person navigation".
##
## The camera stays a sibling of the player rather than its child: the
## dungeon combat bridge holds it and tweens it, which reparenting would break.

const PIVOT_HEIGHT := 1.6
const DISTANCE     := 5.0
## Gap kept between the camera and the wall it was pulled in front of.
const WALL_MARGIN  := 0.3
## Party models the camera is inside of, within this radius, are hidden.
const HIDE_MODEL_RADIUS := 1.0

## Reused by every sync: layer 1 ("world") only, the player excluded.
var _ray: PhysicsRayQueryParameters3D = null


## Offset from the pivot to the camera: `distance` behind the view direction
## given by yaw and pitch (a negative pitch looks down, so the camera rises).
static func offset(yaw: float, pitch: float, distance: float) -> Vector3:
	return Basis.from_euler(Vector3(pitch, yaw, 0.0)) * Vector3(0.0, 0.0, distance)


## Puts `camera` behind `player` (a dungeon_player.gd body) and hides the
## party models it would be inside of. `max_distance` brings it closer than
## DISTANCE (the hub inside a house); the wall pull-in still applies.
func sync(camera: Camera3D, player: CharacterBody3D, max_distance: float = DISTANCE) -> void:
	var yaw: float = player.global_rotation.y
	var pitch: float = player.look_pitch
	var pivot: Vector3 = player.global_position + Vector3(0.0, PIVOT_HEIGHT, 0.0)
	var reach: float = minf(max_distance, DISTANCE)
	var distance: float = minf(reach, distance_to_wall(player, pivot, offset(yaw, pitch, reach)))
	camera.global_position = pivot + offset(yaw, pitch, distance)
	camera.global_rotation = Vector3(pitch, yaw, 0.0)
	player.hide_models_near(camera.global_position, HIDE_MODEL_RADIUS)


## How far behind the pivot the camera can sit before a wall: DISTANCE when
## the line is clear, otherwise WALL_MARGIN short of the hit. It never goes
## past the hit: with the party flat against a wall the camera comes to the
## leader's head (its model is then hidden).
func distance_to_wall(player: CharacterBody3D, pivot: Vector3, full_offset: Vector3) -> float:
	var world: World3D = player.get_world_3d() if player.is_inside_tree() else null
	if world == null:
		return DISTANCE
	if _ray == null:
		_ray = PhysicsRayQueryParameters3D.new()
		_ray.collision_mask = 1  # "world": room bodies and door barriers
		_ray.exclude = [player.get_rid()]
	_ray.from = pivot
	_ray.to = pivot + full_offset
	var hit: Dictionary = world.direct_space_state.intersect_ray(_ray)
	if hit.is_empty():
		return DISTANCE
	var hit_pos: Vector3 = hit["position"]
	return clampf(pivot.distance_to(hit_pos) - WALL_MARGIN, 0.0, DISTANCE)
