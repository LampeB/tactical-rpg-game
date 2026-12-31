class_name FighterSounds
extends RefCounted
## What each fighter sounds like: how its weapon cuts the air and strikes, what it is made
## of, its voice, and whether its steps are heard. The layers are those of BlowSounds.

## By id of EnemyData. Every enemy has a line (tests/unit/test_fight_sounds.gd).
const ENEMIES: Dictionary[String, Dictionary] = {
	"bandit": {"swing": BlowSounds.BLADE, "edge": BlowSounds.CUT, "made_of": BlowSounds.FLESH, "steps": true},
	"bat": {"swing": BlowSounds.BODY, "edge": BlowSounds.BITE, "made_of": BlowSounds.FLESH, "steps": false},
	"dark_mage": {"swing": BlowSounds.STAFF, "edge": BlowSounds.CRUSH, "made_of": BlowSounds.FLESH, "steps": true},
	"forest_elemental": {"swing": BlowSounds.STAFF, "edge": BlowSounds.CRUSH, "made_of": BlowSounds.WOOD, "steps": true},
	"goblin": {"swing": BlowSounds.DAGGER, "edge": BlowSounds.CUT, "made_of": BlowSounds.FLESH, "steps": true},
	"minotaur": {"swing": BlowSounds.HEAVY, "edge": BlowSounds.CRUSH, "made_of": BlowSounds.FLESH, "steps": true},
	"orc": {"swing": BlowSounds.HEAVY, "edge": BlowSounds.CUT, "made_of": BlowSounds.FLESH, "steps": true},
	"skeleton": {"swing": BlowSounds.BLADE, "edge": BlowSounds.CUT, "made_of": BlowSounds.BONE, "steps": true},
	"slime": {"swing": BlowSounds.BODY, "edge": BlowSounds.CRUSH, "made_of": BlowSounds.SLIME, "steps": false},
	"spider": {"swing": BlowSounds.BODY, "edge": BlowSounds.BITE, "made_of": BlowSounds.FLESH, "steps": false},
	"troll": {"swing": BlowSounds.HEAVY, "edge": BlowSounds.CRUSH, "made_of": BlowSounds.WOOD, "steps": true},
	"wolf": {"swing": BlowSounds.BODY, "edge": BlowSounds.BITE, "made_of": BlowSounds.FLESH, "steps": true},
	"wraith": {"swing": BlowSounds.BODY, "edge": BlowSounds.CUT, "made_of": BlowSounds.SPIRIT, "steps": false},
}
## Heroes with a voice, by id of CharacterData.
const HEROES: Array[String] = ["warrior", "mage", "rogue"]
## An enemy made since.
const _UNKNOWN := {"swing": BlowSounds.BLADE, "edge": BlowSounds.CUT, "made_of": BlowSounds.FLESH, "steps": true}

## Weapon of a hero -> swing and edge. A bow or a staff strikes like a stick.
const WEAPONS: Dictionary[int, Array] = {
	Enums.EquipmentCategory.SWORD: [BlowSounds.BLADE, BlowSounds.CUT],
	Enums.EquipmentCategory.DAGGER: [BlowSounds.DAGGER, BlowSounds.CUT],
	Enums.EquipmentCategory.AXE: [BlowSounds.HEAVY, BlowSounds.CUT],
	Enums.EquipmentCategory.MACE: [BlowSounds.HEAVY, BlowSounds.CRUSH],
	Enums.EquipmentCategory.SHIELD: [BlowSounds.HEAVY, BlowSounds.CRUSH],
	Enums.EquipmentCategory.BOW: [BlowSounds.STAFF, BlowSounds.CRUSH],
	Enums.EquipmentCategory.STAFF: [BlowSounds.STAFF, BlowSounds.CRUSH],
}
## Bare hands.
const _FISTS: Array[StringName] = [BlowSounds.BODY, BlowSounds.CRUSH]
## Chestplates that ring, by the start of their id.
const METAL_ARMORS: Array[String] = ["chain_", "plate_"]


## [swing, edge] of a blow by `fighter`: with `weapon`, else with the first it carries.
static func blow_of(fighter: CombatEntity, weapon: ItemData = null) -> Array:
	if fighter.enemy_data:
		var enemy: Dictionary = _enemy(fighter)
		return [enemy["swing"], enemy["edge"]]
	if weapon == null:
		var carried: Array = fighter.get_equipped_weapons()
		weapon = carried[0] if not carried.is_empty() else null
	return WEAPONS.get(weapon.category, _FISTS) if weapon else _FISTS


## What a blow on `fighter` lands on: metal when it guards itself or wears it.
static func made_of(fighter: CombatEntity) -> StringName:
	if fighter.is_defending:
		return BlowSounds.METAL
	if fighter.enemy_data:
		return _enemy(fighter)["made_of"]
	if fighter.grid_inventory:
		for placed: GridInventory.PlacedItem in fighter.grid_inventory.get_all_placed_items():
			if placed.item_data.category != Enums.EquipmentCategory.CHESTPLATE:
				continue
			for start: String in METAL_ARMORS:
				if placed.item_data.id.begins_with(start):
					return BlowSounds.METAL
	return BlowSounds.FLESH


## Name of its recordings, "" for none.
static func voice_of(fighter: CombatEntity) -> StringName:
	if fighter.enemy_data:
		return StringName(fighter.enemy_data.id) if ENEMIES.has(fighter.enemy_data.id) else &""
	if fighter.character_data and fighter.character_data.id in HEROES:
		return StringName(fighter.character_data.id)
	return &""


static func has_steps(fighter: CombatEntity) -> bool:
	return _enemy(fighter)["steps"] if fighter.enemy_data else true


static func _enemy(fighter: CombatEntity) -> Dictionary:
	return ENEMIES.get(fighter.enemy_data.id, _UNKNOWN)
