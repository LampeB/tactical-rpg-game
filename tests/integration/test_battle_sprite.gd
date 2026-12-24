extends GutTest
## Fighters on the battlefield: their own materials, the melee rush, effects and numbers.

const _SpriteScene: PackedScene = preload("res://scenes/battle/ui/battle_sprite.tscn")
const _PopupScene: PackedScene = preload("res://scenes/battle/ui/damage_popup.tscn")
const _TIMEOUT := 6.0

var _world: Node3D


func before_each() -> void:
	_world = Node3D.new()
	_world.position = Vector3(40, 0, 12)  # a dungeon room is never at the origin
	add_child_autofree(_world)


func _spawn(enemy_id: String, slot: Vector3, arena_rotation: float = 0.0) -> Node3D:
	var enemy: EnemyData = load("res://data/enemies/%s.tres" % enemy_id)
	var sprite: Node3D = _SpriteScene.instantiate()
	_world.add_child(sprite)
	sprite.position = slot.rotated(Vector3.UP, arena_rotation)
	sprite.rotation.y = arena_rotation
	sprite.setup(CombatEntity.from_enemy(enemy))
	return sprite


func test_a_flash_shows_on_one_fighter_only() -> void:
	var hit: Node3D = _spawn("wolf", Vector3(5, 0, 0))
	var other: Node3D = _spawn("wolf", Vector3(5, 0, 2))
	hit.play_hurt_animation()
	hit.play_death_animation()
	var hit_materials: Array = hit._get_all_materials()
	var other_materials: Array = other._get_all_materials()
	assert_gt(hit_materials.size(), 0)
	assert_gt(hit_materials[0].get_shader_parameter("glow_energy"), 0.0)
	assert_eq(hit_materials[0].shader, VoxelSurfaces._FADE_SHADER)
	for i in range(other_materials.size()):
		assert_true(other_materials[i].get_shader_parameter("glow_energy") in [null, 0.0])
		assert_eq(other_materials[i].shader, VoxelSurfaces._SHADER)


func test_the_rush_looks_where_it_runs_from_every_door() -> void:
	for turns in range(4):
		var arena: float = turns * PI / 2.0
		var attacker: Node3D = _spawn("goblin", Vector3(5, 0, -1.5), arena)
		var target: Node3D = _spawn("orc", Vector3(-5, 0, 1.5), arena)
		attacker.rush_attack(target)
		await wait_seconds(attacker.RUSH_TURN_TIME + 0.15)
		var looks: Vector3 = attacker._model.global_basis.z.normalized()
		var way: Vector3 = attacker.global_position.direction_to(target.global_position)
		assert_gt(looks.dot(way), 0.99, "arena turned by %d degrees" % (turns * 90))


func test_a_creature_without_clips_goes_to_its_target() -> void:
	var all_species: Array[String] = ["bat", "slime", "spider"]
	for i in range(all_species.size()):
		var species: String = all_species[i]
		var attacker: Node3D = _spawn(species, Vector3(4, 0, 0))
		var target: Node3D = _spawn("orc", Vector3(-1, 0, 0))
		assert_true(attacker.can_rush_attack())
		var home: Vector3 = attacker.global_position
		attacker.rush_attack(target)
		await wait_for_signal(attacker.attack_hit, _TIMEOUT)
		assert_lt(attacker.global_position.distance_to(target.global_position), 1.6, species)
		await wait_for_signal(attacker.animation_finished, _TIMEOUT)
		assert_almost_eq(attacker.global_position, home, Vector3.ONE * 0.01)
		assert_false(attacker.is_rushing())


func test_two_strikes_in_one_rush() -> void:
	for i in range(2):
		var stops: bool = i == 1
		var attacker: Node3D = _spawn("goblin", Vector3(2, 0, 0))
		var target: Node3D = _spawn("orc", Vector3(-1, 0, 0))
		watch_signals(attacker)
		if stops:
			attacker.attack_hit.connect(attacker.stop_striking)
		attacker.rush_attack(target, 2)
		await wait_for_signal(attacker.animation_finished, _TIMEOUT)
		assert_signal_emit_count(attacker, "attack_hit", 1 if stops else 2)


func test_effects_appear_on_the_target() -> void:
	var place: Vector3 = _world.global_position + Vector3(3, 1, 2)
	BattleVFX.spawn_at(_world, place, Enums.SkillVFX.ICE)
	assert_almost_eq((_world.get_child(0) as Node3D).global_position, place, Vector3.ONE * 0.001)


func test_a_projectile_flies_from_the_caster_to_the_target() -> void:
	var from: Vector3 = _world.global_position + Vector3(-5, 1, 0)
	var to: Vector3 = _world.global_position + Vector3(5, 1, 0)
	var flight: float = BattleVFX.spawn_projectile(_world, from, to, Enums.SkillVFX.ICE)
	var projectile: Node3D = _world.get_child(0)
	assert_almost_eq(projectile.global_position, from, Vector3.ONE * 0.001)
	await wait_seconds(flight + 0.1)
	assert_almost_eq(projectile.global_position, to, Vector3.ONE * 0.001)


func test_the_number_stays_on_the_fighter_when_the_camera_moves() -> void:
	var camera := Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()
	var point := Vector3(0, 0, -10)
	var popup: Label = _PopupScene.instantiate()
	add_child_autofree(popup)
	popup.pin_to(camera, point, Vector2.ZERO)
	popup.setup(12, Enums.PopupType.HEAL)
	var gap: Vector2 = popup.position - camera.unproject_position(point)
	camera.position.x = 4.0
	popup._process(0.0)
	assert_almost_eq(popup.position - camera.unproject_position(point), gap, Vector2.ONE * 0.01)
	popup.modulate.a = 0.0
