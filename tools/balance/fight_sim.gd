extends RefCounted
## Plays the fights of the missions without a screen, with the real CombatManager,
## EnemyAI, dungeon generator and heroes of GameManager.party. Used by
## tools/balance/balance_report.gd and by the difficulty tests.
## See docs/combat-system.md ("Difficulty of the missions").

const _MissionLauncher = preload("res://scripts/utils/mission_launcher.gd")

## How the heroes play.
enum Play {
	SIMPLE,    ## basic attacks on a random enemy, no potion: the worst sensible player
	THINKING,  ## best blow on the weakest enemy, spells, potions
}

const _POTION: SkillData = preload("res://data/skills/heal_minor.tres")  ## the starting potion
const STARTING_POTIONS: int = 4
const HURT_IN_FIGHT: float = 0.35  ## below this share of health a potion is drunk
const MAX_TURNS: int = 2000

var play: Play = Play.SIMPLE
var potions: int = 0
var _tree: PassiveTreeData = PassiveTreeDatabase.get_passive_tree()


## Everybody on their feet, full health and mana: what the doctor does.
func rest_party() -> void:
	for id in GameManager.party.squad:
		GameManager.party.initialize_vitals(id, _tree)


## One fight, from the present health of the party, which it changes. Returns
## {"won", "health": share of health left, "down": heroes down, "turns": hero turns}.
func play_fight(encounter: EncounterData) -> Dictionary:
	var party: Party = GameManager.party
	var heroes: Array = []
	for id in party.squad:
		heroes.append(CombatEntity.from_character(party.roster[id], party.grid_inventories[id],
			party.get_passive_bonuses(id, _tree), party.get_current_hp(id), party.get_current_mp(id)))
	var enemies: Array = []
	for data in encounter.enemies:
		enemies.append(CombatEntity.from_enemy(data))

	var manager := CombatManager.new()
	manager.start_combat(encounter, heroes, enemies)
	var turns: int = 0
	var hero_turns: int = 0
	while manager.is_combat_active and turns < MAX_TURNS and not manager.get_alive_players().is_empty():
		turns += 1
		manager.advance_turn()
		if not manager.is_combat_active:
			break
		if manager.current_entity.is_player:
			hero_turns += 1
			_play_hero(manager, manager.current_entity)
		else:
			_play_enemy(manager, manager.current_entity)

	for hero in heroes:
		party.set_current_hp(hero.character_data.id, hero.current_hp, _tree)
		party.set_current_mp(hero.character_data.id, hero.current_mp, _tree)
	return {
		"won": manager.get_alive_enemies().is_empty(),
		"health": measure_health(),
		"down": heroes.size() - manager.get_alive_players().size(),
		"turns": hero_turns,
	}


## A whole mission, rested at the start: the fights of its dungeon from the entrance to
## the boss, health and mana carried over. Returns {"won", "health", "down", "fights",
## "before_boss": share of health at the door of the boss}.
func play_mission(mission: MissionData, rng_seed: int) -> Dictionary:
	rest_party()
	potions = STARTING_POTIONS if play == Play.THINKING else 0
	var encounters: Array[String] = list_encounters(mission, rng_seed)
	var result: Dictionary = {}
	var before_boss: float = 1.0
	for i in range(encounters.size()):
		before_boss = measure_health()
		result = play_fight(load(_MissionLauncher.ENCOUNTERS_DIR + encounters[i] + ".tres"))
		if not result.won:
			break
		_drink_between_fights()
	return {"won": result.won, "health": result.health, "down": result.down,
		"fights": encounters.size(), "before_boss": before_boss}


## The encounters of a mission's dungeon in the order the party meets them, boss last.
static func list_encounters(mission: MissionData, rng_seed: int) -> Array[String]:
	var dungeon: DungeonData = _MissionLauncher.build_dungeon(mission, "sim", rng_seed)
	var rooms: Array = dungeon.rooms.duplicate()
	rooms.sort_custom(func(a: RoomData, b: RoomData) -> bool:
		return a.grid_position.x < b.grid_position.x)
	var found: Array[String] = []
	var boss: String = ""
	for room: RoomData in rooms:
		if room.room_type == Enums.RoomType.BOSS:
			boss = room.encounter_id
		elif not room.encounter_id.is_empty():
			found.append(room.encounter_id)
		for cell in room.combat_cells:
			found.append(cell.encounter_id)
	found.append(boss)
	return found


## Share of the health of the whole squad that is left, 0 to 1.
func measure_health() -> float:
	var left: float = 0.0
	var full: float = 0.0
	for id in GameManager.party.squad:
		left += GameManager.party.get_current_hp(id)
		full += GameManager.party.get_max_hp(id, _tree)
	return left / full


func _play_enemy(manager: CombatManager, enemy: CombatEntity) -> void:
	var choice: Dictionary = EnemyAI.choose_action(enemy, manager.get_alive_players())
	match choice.action:
		Enums.CombatAction.ATTACK:
			manager.execute_attack(enemy, choice.targets[0])
		Enums.CombatAction.SKILL:
			manager.execute_skill(enemy, choice.skill, choice.targets)
		_:
			manager.execute_defend(enemy)


func _play_hero(manager: CombatManager, hero: CombatEntity) -> void:
	var enemies: Array = manager.get_alive_enemies()
	var weapons: Array = hero.get_equipped_weapons()
	var weapon: ItemData = weapons[0] if not weapons.is_empty() else null
	if play == Play.SIMPLE:
		manager.execute_attack(hero, enemies.pick_random(), weapon)
		return
	if _drink_in_fight(manager, hero):
		return

	var target: CombatEntity = enemies[0]
	for enemy: CombatEntity in enemies:
		if enemy.current_hp < target.current_hp:
			target = enemy
	for candidate: ItemData in weapons:
		if candidate.base_power + candidate.magical_power > weapon.base_power + weapon.magical_power:
			weapon = candidate
	var hurt: CombatEntity = _find_hurt(manager)
	var best: SkillData = null
	var best_damage: float = _estimate(hero, target, 1.0, 1.0, weapon)
	for skill: SkillData in hero.get_available_skills():
		if hurt and skill.heal_amount > 0 and hero.can_use_skill(skill):
			manager.execute_skill(hero, skill, [hurt])
			return
		if skill.has_meta("multi_strike_count") or not skill.has_damage() \
				or skill.use_all_mp or not hero.can_use_skill(skill):
			continue
		var damage: float = 0.0
		for enemy: CombatEntity in _list_targets(skill, target, enemies):
			damage += _estimate(hero, enemy, skill.physical_scaling, skill.magical_scaling)
		if damage > best_damage:
			best_damage = damage
			best = skill
	if best:
		manager.execute_skill(hero, best, _list_targets(best, target, enemies))
	else:
		manager.execute_attack(hero, target, weapon)


func _list_targets(skill: SkillData, target: CombatEntity, enemies: Array) -> Array:
	return enemies if skill.target_type == Enums.TargetType.ALL_ENEMIES else [target]


## Average damage without critical hits, no more than what the target has left.
func _estimate(hero: CombatEntity, target: CombatEntity, physical: float, magical: float,
		weapon: ItemData = null) -> float:
	var physical_power: float = weapon.base_power if weapon else hero.get_total_weapon_physical_power()
	var magical_power: float = weapon.magical_power if weapon else hero.get_total_weapon_magical_power()
	var damage: float = (physical_power + hero.get_effective_stat(Enums.Stat.PHYSICAL_ATTACK)) * physical \
		* (1.0 - target.get_effective_stat(Enums.Stat.PHYSICAL_DEFENSE) / 100.0)
	damage += (magical_power + hero.get_effective_stat(Enums.Stat.MAGICAL_ATTACK)) * magical \
		* (1.0 - target.get_effective_stat(Enums.Stat.MAGICAL_DEFENSE) / 100.0)
	return minf(damage, target.current_hp)


## A potion for a hero who is down (it puts them back up) or badly hurt.
func _drink_in_fight(manager: CombatManager, hero: CombatEntity) -> bool:
	var hurt: CombatEntity = _find_hurt(manager)
	if potions <= 0 or hurt == null:
		return false
	potions -= 1
	manager.execute_skill(hero, _POTION, [hurt])
	return true


func _find_hurt(manager: CombatManager) -> CombatEntity:
	for ally: CombatEntity in manager.player_entities:
		if ally.is_dead or float(ally.current_hp) / ally.max_hp < HURT_IN_FIGHT:
			return ally
	return null


## Outside a fight a potion does nothing for a hero who is down.
func _drink_between_fights() -> void:
	for id in GameManager.party.squad:
		var full: int = GameManager.party.get_max_hp(id, _tree)
		while potions > 0 and GameManager.party.get_current_hp(id) > 0 \
				and GameManager.party.get_current_hp(id) < full / 2:
			potions -= 1
			GameManager.party.heal_character(id, _POTION.heal_amount, 0, _tree)
