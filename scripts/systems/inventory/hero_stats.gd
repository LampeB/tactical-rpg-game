class_name HeroStats
extends RefCounted
## The stats of a hero as shown in the menus: gear, linked gems and passives.


## Null when the hero is not in the party. `inventory` replaces their backpack,
## to try another arrangement; `extra_passives` are counted as if they were learnt.
static func entity_of(character_id: String, inventory: GridInventory = null,
		extra_passives: Array = []) -> CombatEntity:
	var party: Party = GameManager.party
	if party == null or not party.roster.has(character_id):
		return null
	return CombatEntity.from_character(party.roster[character_id],
		inventory if inventory else party.grid_inventories.get(character_id),
		party.get_passive_bonuses(character_id, PassiveTreeDatabase.get_passive_tree(),
			extra_passives))


## Chance of a critical hit in percent, luck included, as damage_calculator.gd counts it.
static func critical_chance(entity: CombatEntity) -> float:
	var chance: float = Constants.BASE_CRITICAL_RATE \
		+ entity.get_effective_stat(Enums.Stat.LUCK) * Constants.LUCK_CRIT_SCALING \
		+ entity.get_effective_stat(Enums.Stat.CRITICAL_RATE) / 100.0
	return clampf(chance, 0.0, Constants.MAX_CRITICAL_RATE) * 100.0
