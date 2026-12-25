extends GutTest
## The missions are gentle and get harder one after the other
## (docs/decisions/2026-12-25-gentle-difficulty.md), measured with the party of a new
## game and a player who only strikes at random. Numbers: tools/balance/balance_report.tscn.

const FightSim := preload("res://tools/balance/fight_sim.gd")
const MISSION_IDS: Array[String] = ["mission_easy_01", "mission_medium_01", "mission_hard_01"]
const RUNS: int = 40

var _sim: FightSim


func before_each() -> void:
	GameManager.new_game()
	_sim = FightSim.new()


func after_each() -> void:
	randomize()


func test_missions_are_won_and_cost_more_and_more_health() -> void:
	var health_before: float = 1.0
	for id in MISSION_IDS:
		var won: int = 0
		var health: float = 0.0
		for i in range(RUNS):
			seed(i)
			var run: Dictionary = _sim.play_mission(MissionDatabase.get_mission(id), i)
			won += int(run.won)
			health += run.health / RUNS
		assert_gte(won, int(RUNS * 0.85), "%s is lost too often" % id)
		assert_lt(health, health_before - 0.05, "%s should be harder than the one before" % id)
		health_before = health


func test_no_blow_takes_down_a_rested_hero() -> void:
	seed(0)
	var enemies: Dictionary = {}
	for id in MISSION_IDS:
		for i in range(RUNS):
			for encounter_id in FightSim.list_encounters(MissionDatabase.get_mission(id), i):
				var encounter: EncounterData = load(MissionLauncher.ENCOUNTERS_DIR + encounter_id + ".tres")
				for enemy in encounter.enemies:
					enemies[enemy.id] = enemy
	var party: Party = GameManager.party
	for enemy: EnemyData in enemies.values():
		var source: CombatEntity = CombatEntity.from_enemy(enemy)
		for hero_id in party.squad:
			var hero: CombatEntity = CombatEntity.from_character(
				party.roster[hero_id], party.grid_inventories[hero_id])
			var scalings: Array = [Vector2(1.0, 0.0)]
			for skill in enemy.skills:
				scalings.append(Vector2(skill.physical_scaling, skill.magical_scaling))
			for scaling: Vector2 in scalings:
				# Often enough to see critical hits.
				for i in range(100):
					var blow: Dictionary = DamageCalculator.calculate_damage(source, hero, scaling.x, scaling.y)
					if blow.amount >= hero.max_hp:
						fail_test("%s takes down %s in one blow" % [enemy.id, hero_id])
						return
	assert_gt(enemies.size(), 3)


func test_the_mission_dungeon_ends_with_its_boss() -> void:
	for id in MISSION_IDS:
		var mission: MissionData = MissionDatabase.get_mission(id)
		assert_eq(FightSim.list_encounters(mission, 1).back(), MissionLauncher.boss_encounter_id(mission))
