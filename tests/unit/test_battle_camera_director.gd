extends GutTest
## BattleCameraDirector: orbit arcs, preset placement, menu shots and the shot of the battlefield.

const _Bridge := preload("res://scenes/dungeon_world/dungeon_combat_bridge.gd")
const _CONFIG := "res://data/battle/default_camera_config.tres"
const _HERO := 0


## The fighters of the fight, as the director asks for them.
class _Fight extends Node:
	var spots: Dictionary = {}  ## CombatEntity -> Node3D
	var active: CombatEntity = null

	func add(at: Vector3) -> CombatEntity:
		var entity := CombatEntity.new()
		var model := Node3D.new()
		add_child(model)
		model.global_position = at
		spots[entity] = model
		return entity

	func get_entity_sprite(entity: CombatEntity) -> Node3D:
		return spots.get(entity)

	func get_other_positions(entity: CombatEntity) -> Array[Vector3]:
		var positions: Array[Vector3] = []
		for other: CombatEntity in spots:
			if other != entity:
				positions.append(spots[other].global_position)
		return positions

	func get_active_entity() -> CombatEntity:
		return active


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
	_director.config = load(_CONFIG)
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


# =============================================================
# Menu shots
# =============================================================

## The slots of a dungeon fight, or of the battle scene, in an arena turned by `turn`.
func _start_fight(in_dungeon: bool, turn: float = 0.0) -> _Fight:
	var fight := _Fight.new()
	add_child_autofree(fight)
	var slots: Array = []
	if in_dungeon:
		var bridge: Node = autofree(_Bridge.new())
		_director.config = bridge._make_camera_config()
		slots = _Bridge._PLAYER_POSITIONS + _Bridge._ENEMY_POSITIONS
	else:
		var formation: BattleFormation = load("res://data/battle/default_formation.tres")
		_director.config = load(_CONFIG).duplicate(true)
		slots.append_array(formation.player_positions)
		slots.append_array(formation.enemy_positions)
	_director.arena_center = Vector3(40, 3, -20)
	_director.arena_rotation_y = turn
	_director._orchestrator = fight
	for slot: Vector3 in slots:
		fight.add(_director.arena_center + slot.rotated(Vector3.UP, turn))
	return fight


func _finish_move() -> void:
	_director._tween.custom_step(10.0)


## Where the middle of the hero is on the screen, as a share of it.
func _see(entity: CombatEntity, height: float) -> Vector2:
	var at: Vector3 = _director.get_entity_anchor(entity) + Vector3.UP * height
	return _camera.unproject_position(at) / _camera.get_viewport().get_visible_rect().size


func _assert_hero_in_place(entity: CombatEntity, height: float, text: String) -> void:
	var seen: Vector2 = _see(entity, height)
	assert_almost_eq(seen, _director.config.menu_hero_at, Vector2(0.01, 0.01), text)


func _menu_presets() -> Array:
	var config: BattleCameraConfig = _director.config
	return [config.player_turn, config.attack, config.skill, config.item, config.defend, config.flee]


func test_menu_shots_leave_the_hero_at_the_same_place() -> void:
	for in_dungeon: bool in [false, true]:
		var fight: _Fight = _start_fight(in_dungeon, PI / 2.0 if in_dungeon else 0.0)
		for hero: CombatEntity in fight.spots.keys().slice(0, 4):
			for preset: BattleCameraPreset in _menu_presets():
				for is_open: bool in [false, true]:
					_director._show_menu_shot(preset, hero, is_open)
					_finish_move()
					_assert_hero_in_place(hero, preset.look_offset.y, preset.preset_name)


func test_nobody_hides_the_hero_from_the_menu_camera() -> void:
	for in_dungeon: bool in [false, true]:
		var fight: _Fight = _start_fight(in_dungeon, PI / 2.0 if in_dungeon else 0.0)
		for hero: CombatEntity in fight.spots.keys().slice(0, 4):
			for preset: BattleCameraPreset in _menu_presets():
				for is_open: bool in [false, true]:
					_director._show_menu_shot(preset, hero, is_open)
					_finish_move()
					var anchor: Vector3 = _director.get_entity_anchor(hero)
					var room: float = BattleCameraDirector._measure_room(_camera.global_position,
						anchor, fight.get_other_positions(hero))
					assert_gt(room, 0.6, "%s, hero at %s" % [preset.preset_name, anchor])


func test_the_hero_does_not_leave_their_place_between_two_menu_shots() -> void:
	var fight: _Fight = _start_fight(false)
	var hero: CombatEntity = fight.spots.keys()[_HERO]
	var config: BattleCameraConfig = _director.config
	config.item.look_offset.y = config.player_turn.look_offset.y
	_director._show_menu_shot(config.player_turn, hero)
	_finish_move()
	var start: Vector3 = _camera.global_position
	_director._show_menu_shot(config.item, hero)
	for i in range(4):
		_director._tween.custom_step(config.item.transition_duration / 5.0)
		_assert_hero_in_place(hero, config.item.look_offset.y, "step %d" % i)
	_finish_move()
	assert_gt(start.distance_to(_camera.global_position), 0.5, "the camera has moved")


## From anywhere a blow can leave the camera: no jump at the start, no spin on the way.
func test_a_swing_starts_from_the_camera_and_turns_half_a_turn_at_most() -> void:
	var fight: _Fight = _start_fight(false)
	var hero: CombatEntity = fight.spots.keys()[3]
	for step in range(16):
		_camera.global_position = _director.arena_center + Vector3(-5, 1.6, -4)
		_camera.global_rotation = Vector3(-0.1, step * TAU / 16.0, 0)
		_camera.fov = 50.0
		var seen_at: float = _camera.global_rotation.y
		var before: Transform3D = _camera.global_transform
		var to_hero: Vector3 = _director.get_entity_anchor(hero) - _camera.global_position
		var was_in_view: bool = (-_camera.global_basis.z).angle_to(to_hero) < PI / 4.0
		_director._last_shot = []
		_director._on_player_turn_ready(hero)
		_director._tween.custom_step(0.0001)
		assert_almost_eq(_camera.global_position, before.origin, Vector3.ONE * 0.01)
		assert_almost_eq(_camera.global_basis.z, before.basis.z, Vector3.ONE * 0.01)
		assert_almost_eq(_camera.fov, 50.0, 0.01)
		var turned: float = 0.0
		for i in range(40):
			_director._tween.custom_step(_director.config.player_turn.transition_duration / 40.0)
			turned += angle_difference(seen_at, _camera.global_rotation.y)
			seen_at = _camera.global_rotation.y
		if not was_in_view:
			assert_lt(absf(turned), PI + 0.01, "looking %d degrees" % roundi(rad_to_deg(before.basis.get_euler().y)))


func test_opening_a_list_comes_closer_and_going_back_returns() -> void:
	var fight: _Fight = _start_fight(false)
	var hero: CombatEntity = fight.spots.keys()[_HERO]
	fight.active = hero
	_director._on_player_turn_ready(hero)
	_finish_move()
	var rest: Vector3 = _camera.global_position
	_director._on_action_category_hovered(Enums.CombatAction.SKILL, hero)
	_finish_move()
	var anchor: Vector3 = _director.get_entity_anchor(hero)
	var hovered: float = _camera.global_position.distance_to(anchor)
	_director._on_action_category_selected(Enums.CombatAction.SKILL, hero)
	_finish_move()
	assert_lt(_camera.global_position.distance_to(anchor), hovered)
	_director._on_action_menu_returned(hero)
	_finish_move()
	assert_almost_eq(_camera.global_position, rest, Vector3.ONE * 0.01)


# =============================================================
# The battlefield
# =============================================================

func test_choosing_an_enemy_shows_every_fighter_from_behind_the_party() -> void:
	for in_dungeon: bool in [false, true]:
		var fight: _Fight = _start_fight(in_dungeon)
		for hero: CombatEntity in fight.spots.keys().slice(0, 4):
			_director._on_player_turn_ready(hero)
			_finish_move()
			_director._on_target_selection_started(hero, Enums.TargetType.SINGLE_ENEMY)
			_finish_move()
			assert_lt(_camera.global_position.x, _director.get_entity_anchor(hero).x, "behind the hero")
			for fighter: CombatEntity in fight.spots.keys().slice(4):
				var seen: Vector2 = _see(fighter, 1.0)
				assert_true(Rect2(0.05, 0.05, 0.9, 0.8).has_point(seen), "enemy seen at %s" % seen)


func test_the_way_to_the_battlefield_passes_beside_the_hero() -> void:
	var fight: _Fight = _start_fight(true)
	for hero: CombatEntity in fight.spots.keys().slice(0, 4):
		_director._on_player_turn_ready(hero)
		_finish_move()
		_director._on_target_selection_started(hero, Enums.TargetType.SINGLE_ENEMY)
		var anchor: Vector3 = _director.get_entity_anchor(hero)
		for i in range(19):
			_director._tween.custom_step(_director.config.target_swing_time / 20.0)
			var offset: Vector3 = _camera.global_position - anchor
			assert_gt(Vector2(offset.x, offset.z).length(), 1.5, "never through the hero")


func test_an_action_on_oneself_leaves_the_camera_on_the_hero() -> void:
	var fight: _Fight = _start_fight(false)
	var hero: CombatEntity = fight.spots.keys()[_HERO]
	_director._on_player_turn_ready(hero)
	_finish_move()
	var before: Transform3D = _camera.global_transform
	_director._on_target_selection_started(hero, Enums.TargetType.SELF)
	_finish_move()
	assert_eq(_camera.global_transform, before)


func test_a_rush_is_filmed_from_the_side_of_the_blow() -> void:
	var fight: _Fight = _start_fight(false)
	var fighters: Array = fight.spots.values()
	var attacker: Node3D = fighters[0]
	var target: Node3D = fighters[4]
	var middle: Vector3 = (attacker.global_position + target.global_position) / 2.0
	for side: float in [2.5, -2.5]:  # someone stands on the side the camera comes from
		_camera.global_position = attacker.global_position + Vector3(0, 2, side)
		(fighters[1] as Node3D).global_position = middle + Vector3(0, 0, side)
		var cinematic := AttackCinematic.new()
		add_child_autofree(cinematic)
		cinematic.start(_camera, attacker, target, [fighters[1]])
		assert_gt(cinematic._impact_off.dot(cinematic._side), 0.0)
		cinematic.set_process(false)
