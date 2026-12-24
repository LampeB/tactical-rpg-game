extends GutTest
## BattleCameraDirector: orbit arcs and preset placement.

var _director: BattleCameraDirector
var _camera: Camera3D


func before_each() -> void:
	_camera = Camera3D.new()
	add_child_autofree(_camera)
	_director = BattleCameraDirector.new()
	add_child_autofree(_director)
	_director.camera = _camera


func test_orbit_angle_shortest_stays_within_half_turn() -> void:
	# Dungeon intro: start at the player's eyes on the party side, home shot nearby.
	var start: float = atan2(-6.0, 0.0)
	var home: float = atan2(-7.0, 2.2)
	var diff: float = BattleCameraDirector.orbit_angle(start, home, true)
	assert_almost_eq(diff, home - start, 0.001, "Short arc goes straight to the home angle")
	assert_lt(absf(diff), PI)


func test_orbit_angle_shortest_wraps_across_pi() -> void:
	var diff: float = BattleCameraDirector.orbit_angle(PI - 0.1, -PI + 0.1, true)
	assert_almost_eq(diff, 0.2, 0.001, "Crossing ±PI takes the 0.2 rad arc, not the long way")


func test_orbit_angle_default_turns_at_least_a_quarter() -> void:
	var diff: float = BattleCameraDirector.orbit_angle(0.0, 0.3, false)
	assert_gt(diff, PI * 0.5, "Battle intro keeps its sweeping turn")


func test_apply_preset_mirror_flips_x_around_arena_center() -> void:
	var preset := BattleCameraPreset.new()
	preset.position_offset = Vector3(2.0, 1.0, 3.0)
	preset.look_offset = Vector3(1.0, 0.5, 0.0)
	preset.transition_duration = 0.0
	_director.arena_center = Vector3(10.0, 0.0, 0.0)
	_director.apply_preset(preset, null, true)
	assert_almost_eq(_camera.global_position.x, 8.0, 0.001, "Mirrored shot sits on the other side")
	assert_almost_eq(_camera.global_position.z, 3.0, 0.001, "z offset unchanged by the mirror")


func test_apply_preset_without_camera_does_nothing() -> void:
	_director.camera = null
	var preset := BattleCameraPreset.new()
	_director.apply_preset(preset)
	assert_true(true, "No crash without a camera")


func test_choosing_an_ally_frames_the_party() -> void:
	_director.config = load("res://data/battle/default_camera_config.tres")
	var ally_types: Array[int] = [Enums.TargetType.SINGLE_ALLY, Enums.TargetType.ALL_ALLIES]
	for i in range(ally_types.size()):
		_director._on_target_selection_started(null, ally_types[i])
		await wait_seconds(0.4)
		var looks: Vector3 = -_camera.global_basis.z
		assert_lt(looks.x, 0.0, "the camera looks at the heroes' side")
		_director._on_target_selection_started(null, Enums.TargetType.SINGLE_ENEMY)
		await wait_seconds(0.6)
		looks = -_camera.global_basis.z
		assert_gt(looks.x, 0.0, "and at the enemies' side for an attack")
