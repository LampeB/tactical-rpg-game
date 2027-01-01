extends GutTest
## Fighters on the battlefield: their own materials, the melee rush, effects and numbers.

const _SpriteScene: PackedScene = preload("res://scenes/battle/ui/battle_sprite.tscn")
const _PopupScene: PackedScene = preload("res://scenes/battle/ui/damage_popup.tscn")
const _TIMEOUT := 6.0

var _world: Node3D


func before_each() -> void:
	GameManager.new_game()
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
	for i in range(other_materials.size()):
		assert_true(other_materials[i].get_shader_parameter("glow_energy") in [null, 0.0])
	await wait_seconds(hit.FALL_TIME + 0.4)  # it falls first
	assert_eq(hit_materials[0].shader, VoxelSurfaces._FADE_SHADER)
	assert_gt(hit_materials[0].get_shader_parameter("fade"), 0.0)
	for i in range(other_materials.size()):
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


func test_a_beast_goes_to_its_target() -> void:
	var all_species: Array[String] = ["wolf", "bat", "slime", "spider"]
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


func test_a_beast_goes_on_from_the_beat_of_its_wings() -> void:
	var bat: Node3D = _spawn("bat", Vector3(4, 0, 0))
	await wait_seconds(0.5)
	var wing: Node3D = bat._model.find_child("LeftWing", true, false)
	bat._animator._clips.apply_at(0.1)
	var before: Basis = wing.basis
	assert_false(before.is_equal_approx(Basis.IDENTITY))
	bat._play_clip("hurt")
	assert_true(wing.basis.is_equal_approx(before))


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


func _spawn_hero(ids: Array[String] = []) -> Node3D:
	var hero: CharacterData = GameManager.party.roster["warrior"]
	var pack := GridInventory.new(hero.grid_template)
	for i in range(ids.size()):
		var placed := GridInventory.PlacedItem.new()
		placed.item_data = ItemDatabase.get_item(ids[i])
		pack.placed_items.append(placed)
	var sprite: Node3D = _SpriteScene.instantiate()
	_world.add_child(sprite)
	sprite.setup(CombatEntity.from_character(hero, pack, {}))
	return sprite


func _hip_height(sprite: Node3D) -> float:
	return (sprite.find_child("Hip", true, false) as Node3D).global_position.y


func _hip_standing(sprite: Node3D) -> float:
	return (sprite.find_child("Hip", true, false) as Node3D).position.y


func test_a_spell_leaves_before_the_cast_ends() -> void:
	var hero: Node3D = _spawn_hero()
	watch_signals(hero)
	hero.play_cast_animation()
	hero._pose_player._process(0.5)
	assert_signal_not_emitted(hero, "animation_finished")
	hero._pose_player._process(0.2)
	assert_signal_emit_count(hero, "animation_finished", 1)
	assert_true(hero._pose_player.is_playing(), "the arm still comes back")
	hero._pose_player._process(5.0)
	assert_signal_emit_count(hero, "animation_finished", 1)
	assert_true(hero._animator.is_processing(), "idle again")


func test_an_action_cut_short_still_ends() -> void:
	var hero: Node3D = _spawn_hero()
	watch_signals(hero)
	hero.play_defend_animation()
	hero.set_stance(hero.Stance.MELEE)
	assert_signal_emit_count(hero, "animation_finished", 1)


func test_a_hero_falls_stays_down_and_gets_up() -> void:
	var hero: Node3D = _spawn_hero()
	var standing: float = _hip_height(hero)
	hero.show_ko_pose()
	hero._pose_player._process(5.0)
	assert_lt(_hip_height(hero), standing * 0.3, "on the ground")
	hero._pose_player._process(5.0)
	assert_lt(_hip_height(hero), standing * 0.3, "and stays there")
	hero.stand_up()
	hero._pose_player._process(5.0)
	assert_almost_eq(_hip_height(hero), standing, 0.02)
	assert_true(hero._animator.is_processing(), "idle again")


func test_a_hero_already_down_does_not_fall_again() -> void:
	var hero: Node3D = _SpriteScene.instantiate()
	_world.add_child(hero)
	var entity: CombatEntity = CombatEntity.from_character(GameManager.party.roster["warrior"], null, {})
	entity.is_dead = true
	hero.setup(entity)
	hero.show_ko_pose()
	assert_lt(_hip_height(hero), 0.3)


func test_a_hero_struck_down_while_attacking_falls_once_back() -> void:
	var hero: Node3D = _spawn_hero()
	var home: Vector3 = hero.global_position
	var standing: float = _hip_height(hero)
	var target: Node3D = _spawn("orc", Vector3(3, 0, 0))
	hero.rush_attack(target)
	await wait_for_signal(hero.attack_hit, _TIMEOUT)
	hero._entity.is_dead = true
	hero.show_ko_pose()
	await wait_for_signal(hero.animation_finished, _TIMEOUT)
	assert_almost_eq(hero.global_position, home, Vector3.ONE * 0.01)
	hero._pose_player._process(5.0)
	assert_lt(_hip_height(hero), standing * 0.3)


func test_a_dead_enemy_is_seen_falling_then_fades() -> void:
	var enemy: Node3D = _spawn("bandit", Vector3(5, 0, 0))
	enemy._entity.is_dead = true
	enemy.play_death_animation()
	await wait_seconds(1.3)
	assert_lt(_hip_height(enemy), 0.5, "on the ground")
	assert_eq(enemy._own_copies[0].shader, VoxelSurfaces._SHADER, "still there")
	await wait_for_signal(enemy.animation_finished, _TIMEOUT)
	assert_almost_eq(enemy._own_copies[0].get_shader_parameter("fade"), 1.0, 0.01)


func test_a_dead_beast_falls_then_fades() -> void:
	var wolf: Node3D = _spawn("wolf", Vector3(5, 0, 0))
	wolf._entity.is_dead = true
	wolf.play_death_animation()
	assert_false(wolf._animator.is_processing(), "it does not breathe any more")
	await wait_seconds(1.3)
	var body: Node3D = wolf._model.find_child("Body", true, false)
	assert_lt(body.global_position.y, 0.3, "on the ground")
	assert_eq(wolf._own_copies[0].shader, VoxelSurfaces._SHADER, "still there")
	await wait_for_signal(wolf.animation_finished, _TIMEOUT)
	assert_almost_eq(wolf._own_copies[0].get_shader_parameter("fade"), 1.0, 0.01)


func test_every_size_of_body_lies_on_the_ground() -> void:
	var species: Array[String] = ["goblin", "bandit", "troll"]
	for i in range(species.size()):
		var enemy: Node3D = _spawn(species[i], Vector3(5, 0, 0))
		enemy._entity.is_dead = true
		enemy.play_death_animation()
		enemy._pose_player._process(5.0)
		assert_between(_hip_height(enemy), 0.0, _hip_standing(enemy) * 0.15, species[i])


func test_a_blow_shakes_only_a_fighter_who_stands() -> void:
	var hero: Node3D = _spawn_hero()
	hero.play_hurt_animation()
	assert_true(hero._pose_player.is_playing())
	hero.show_ko_pose()
	hero._pose_player._process(5.0)
	hero._entity.is_dead = true
	hero.play_hurt_animation()
	assert_false(hero._pose_player.is_playing(), "the body stays down")


func test_each_weapon_has_its_blow() -> void:
	assert_eq(_spawn_hero(["sword_common"])._strike_clip(0), "attack_slash")
	assert_eq(_spawn_hero(["sword_common"])._strike_clip(1), "attack_slash_back")
	assert_eq(_spawn_hero(["mace_common"])._strike_clip(1), "attack_heavy")


func test_the_clips_of_the_library_are_complete() -> void:
	var events: Dictionary[String, String] = {"attack_slash": "hit", "attack_slash_back": "hit",
		"attack_heavy": "hit", "cast": "release"}
	var names: Array[String] = ["run", "stance_melee", "stance_spell", "stance_guard", "stance_bow", "attack_slash",
		"attack_slash_back", "attack_heavy", "cast", "defend", "hurt", "death", "stand_up"]
	for clip_name in names:
		var clip: Dictionary = PoseAnimPlayer.load_clip(clip_name)
		assert_false(clip.is_empty(), clip_name)
		if events.has(clip_name):
			assert_true(clip["events"].has(events[clip_name]), clip_name)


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


func test_a_blow_is_announced_in_time_for_its_sound() -> void:
	for id in ["goblin", "bat"]:  # with a clip, and throwing its body
		var attacker: Node3D = _spawn(id, Vector3(-2, 0, 0))
		var target: Node3D = _spawn("goblin", Vector3(2, 0, 0))
		var leads: Array[float] = []
		var steps: Array[int] = [0]
		var clocks: Array[SceneTreeTimer] = []  # the time of the game
		attacker.strike_started.connect(func(lead: float) -> void:
			leads.append(lead)
			clocks.append(get_tree().create_timer(10.0)))
		attacker.stepped.connect(func() -> void: steps[0] += 1)
		attacker.rush_attack(target)
		await wait_for_signal(attacker.attack_hit, _TIMEOUT)
		assert_eq(leads.size(), 1, id)
		assert_almost_eq(10.0 - clocks[0].time_left, leads[0], 0.15, id)
		assert_gt(steps[0], 0, "%s runs" % id)
