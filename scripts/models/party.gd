class_name Party
extends RefCounted
## Runtime party state: roster of characters, active squad, shared item stash.

signal squad_changed()
signal roster_changed()
signal stash_changed()
signal passives_changed(character_id: String)
signal vitals_changed(character_id: String)

## All recruited characters (by id -> CharacterData).
var roster: Dictionary = {}

## Active squad member IDs (up to MAX_SQUAD_SIZE).
var squad: Array[String] = []

## Shared item stash (items not equipped on any character).
var stash: Array = [] ## of ItemData

## In a dungeon the stash is closed: what lies in the room takes its place (get_store()).
var is_stash_closed: bool = false
var _ground: Array = [] ## of ItemData, owned by dungeon_ground.gd

## Persistent grid inventories (character_id -> GridInventory).
var grid_inventories: Dictionary = {}

## Unlocked passive skill tree nodes (character_id -> Array[String] of node IDs).
var unlocked_passives: Dictionary = {}

## Spell recipes each hero has assembled once (character_id -> Array of skill IDs).
var known_recipes: Dictionary = {}

## Known recipes not yet looked at on the Spells page, same shape. Not saved.
var unseen_recipes: Dictionary = {}

## Runtime HP/MP state per character (character_id -> {"current_hp": int, "current_mp": int}).
var character_vitals: Dictionary = {}

## Backpack upgrade state per character.
## Key: character_id -> { "tier": int, "purchased_cells": Array }
## purchased_cells holds every Vector2i cell the player individually unlocked.
var backpack_states: Dictionary = {}

## Quest items collected by the party. Not stored in the grid inventory.
## Key: item_id (String) -> count (int).
var quest_items: Dictionary = {}

func add_to_roster(character: CharacterData) -> bool:
	if roster.size() >= Constants.MAX_ROSTER_SIZE:
		return false
	if roster.has(character.id):
		return false
	# Store a duplicate — roster stats are save-local and may be permanently
	# mutated (Deviled Bargain stat costs, future level-ups). Storing the
	# shared CharacterDatabase resource would leak mutations into other
	# games/saves. Shallow duplicate is intentional: nested resources
	# (skills, models, grid templates) are never mutated per character.
	var copy: CharacterData = character.duplicate() as CharacterData
	roster[copy.id] = copy
	# Create persistent grid inventory with tier-aware template.
	if not grid_inventories.has(copy.id):
		var bp_state := get_or_init_backpack_state(copy)
		if not copy.backpack_tiers.is_empty():
			var tpl := BackpackUpgradeSystem.build_grid_template(copy, bp_state)
			grid_inventories[copy.id] = GridInventory.new(tpl)
		elif copy.grid_template:
			grid_inventories[copy.id] = GridInventory.new(copy.grid_template)
	if grid_inventories.has(copy.id):
		grid_inventories[copy.id].commands_plants = copy.commands_plants
	roster_changed.emit()
	# Auto-add to squad if there's room
	if squad.size() < Constants.MAX_SQUAD_SIZE:
		squad.append(copy.id)
		squad_changed.emit()
	return true

func remove_from_roster(character_id: String) -> void:
	roster.erase(character_id)
	squad.erase(character_id)
	grid_inventories.erase(character_id)
	character_vitals.erase(character_id)
	backpack_states.erase(character_id)
	known_recipes.erase(character_id)
	unseen_recipes.erase(character_id)
	roster_changed.emit()
	squad_changed.emit()


## Returns all characters in the roster as an Array of CharacterData.
func get_full_roster() -> Array:
	return roster.values()


## Returns (or initialises) the backpack state dict for a character.
## State format: { "tier": int, "purchased_cells": Array }
## Bootstraps from T1 config (no purchased cells = just the initial block).
## Falls back to grid_template dimensions if backpack_tiers is not configured.
func get_or_init_backpack_state(character: CharacterData) -> Dictionary:
	if backpack_states.has(character.id):
		var existing: Dictionary = backpack_states[character.id]
		# Migrate old "unlocked_cells" saves: discard count, start fresh on this tier.
		if not existing.has("purchased_cells"):
			existing["purchased_cells"] = []
		return existing

	var state: Dictionary = {"tier": 0, "purchased_cells": []}
	backpack_states[character.id] = state
	return state

func set_squad(member_ids: Array[String]) -> void:
	squad = member_ids.slice(0, Constants.MAX_SQUAD_SIZE)
	squad_changed.emit()

## True when no hero of the squad is standing.
func is_squad_down() -> bool:
	for id in squad:
		if get_current_hp(id) > 0:
			return false
	return true


func get_squad_members() -> Array:
	var members: Array = []
	for id in squad:
		if roster.has(id):
			members.append(roster[id])
	return members

func add_to_stash(item: ItemData) -> bool:
	if stash.size() >= Constants.MAX_STASH_SLOTS:
		return false
	stash.append(item)
	stash_changed.emit()
	return true


func force_add_to_stash(item: ItemData) -> void:
	## Emergency add — used only when an item has no other home (cancel-drag
	## fallback) or is given only once (mission rewards).
	stash.append(item)
	stash_changed.emit()

func remove_from_stash(item: ItemData) -> void:
	var idx := stash.find(item)
	if idx >= 0:
		stash.remove_at(idx)
		stash_changed.emit()

func get_stash_size() -> int:
	return stash.size()


# ---------------------------------------------------------------------------
# The store: the stash, or the ground of the room in a dungeon
# ---------------------------------------------------------------------------

func close_stash(ground: Array) -> void:
	is_stash_closed = true
	_ground = ground


func open_stash() -> void:
	is_stash_closed = false
	_ground = []


## Where the party's screens take items from and put them back.
func get_store() -> Array:
	return _ground if is_stash_closed else stash


## "in the stash" or "on the ground".
func tell_store() -> String:
	return "on the ground" if is_stash_closed else "in the stash"


## The ground takes everything.
func is_store_full() -> bool:
	return not is_stash_closed and stash.size() >= Constants.MAX_STASH_SLOTS


func add_to_store(item: ItemData) -> bool:
	if is_store_full():
		return false
	force_add_to_store(item)
	return true


## Even when it is full: the item would be lost otherwise.
func force_add_to_store(item: ItemData) -> void:
	get_store().append(item)
	stash_changed.emit()


func remove_from_store(item: ItemData) -> void:
	var index: int = get_store().find(item)
	if index >= 0:
		get_store().remove_at(index)
		stash_changed.emit()


## An item given to the party: to the stash or, in a dungeon, to the first backpack with
## room for it (`first_id` before the others), else on the ground. Returns where it is,
## "" when the stash is full and refuses it.
func receive(item: ItemData, first_id: String = "") -> String:
	if not is_stash_closed:
		return tell_store() if add_to_stash(item) else ""
	var heroes: Array = squad.duplicate()
	if first_id in heroes:
		heroes.erase(first_id)
		heroes.push_front(first_id)
	for i in range(heroes.size()):
		var inventory: GridInventory = grid_inventories.get(heroes[i])
		if inventory == null or item.shape == null:
			continue
		var place: Dictionary = ItemPlacer.find_best(inventory, item)
		if not place.is_empty() and inventory.place_item(item, place["pos"], place["rotation"]):
			return "in %s's backpack" % roster[heroes[i]].display_name
	force_add_to_store(item)
	return tell_store()


## The cheapest item of the squad's backpacks that `matches` accepts, as
## {"hero_id", "placed"}, or {}.
func find_carried(matches: Callable) -> Dictionary:
	var found: Dictionary = {}
	for i in range(squad.size()):
		var inventory: GridInventory = grid_inventories.get(squad[i])
		if inventory == null:
			continue
		for placed in inventory.get_all_placed_items():
			if matches.call(placed.item_data) \
					and (found.is_empty() or placed.item_data.base_price < found["placed"].item_data.base_price):
				found = {"hero_id": squad[i], "placed": placed}
	return found


## What the party can use up from here: the store and, in a dungeon, the backpacks too.
func list_reachable() -> Array:
	return get_store() + list_carried() if is_stash_closed else stash


## The items in the squad's backpacks.
func list_carried() -> Array:
	var items: Array = []
	for i in range(squad.size()):
		var inventory: GridInventory = grid_inventories.get(squad[i])
		if inventory:
			for placed in inventory.get_all_placed_items():
				items.append(placed.item_data)
	return items


# === Quest Items ===

func add_quest_item(item_id: String, qty: int = 1) -> void:
	quest_items[item_id] = quest_items.get(item_id, 0) + qty

func remove_quest_item(item_id: String, qty: int = 1) -> void:
	var current: int = quest_items.get(item_id, 0)
	var remaining: int = current - qty
	if remaining <= 0:
		quest_items.erase(item_id)
	else:
		quest_items[item_id] = remaining

func get_quest_item_count(item_id: String) -> int:
	return quest_items.get(item_id, 0)


# === Spell recipes ===

## The hero learns every recipe assembled in their backpack. Returns the new ones.
func learn_recipes(character_id: String) -> Array[SpellRecipe]:
	var learned: Array[SpellRecipe] = []
	var inventory: GridInventory = grid_inventories.get(character_id)
	if inventory == null:
		return learned
	if not known_recipes.has(character_id):
		known_recipes[character_id] = []
	for assembly in SpellBook.get_assembled(inventory):
		if not knows_recipe(character_id, assembly.recipe):
			known_recipes[character_id].append(assembly.recipe.skill.id)
			learned.append(assembly.recipe)
	return learned


func knows_recipe(character_id: String, recipe: SpellRecipe) -> bool:
	return recipe.skill.id in known_recipes.get(character_id, [])


# === Passive Skill Tree ===

func unlock_passive(character_id: String, node_id: String) -> void:
	if not unlocked_passives.has(character_id):
		unlocked_passives[character_id] = []
	var nodes: Array = unlocked_passives[character_id]
	if not nodes.has(node_id):
		nodes.append(node_id)
		passives_changed.emit(character_id)


func is_passive_unlocked(character_id: String, node_id: String) -> bool:
	if not unlocked_passives.has(character_id):
		return false
	return unlocked_passives[character_id].has(node_id)


func get_unlocked_passives(character_id: String) -> Array:
	if not unlocked_passives.has(character_id):
		return []
	return unlocked_passives[character_id]


## Compute passive bonuses for a character. Requires a PassiveTreeData
## (caller must look it up since Party can't reference autoloads).
## `extra`: ids counted as if they were unlocked too.
func get_passive_bonuses(character_id: String, tree: PassiveTreeData, extra: Array = []) -> Dictionary:
	var stat_mods: Array = []
	var effects: Array = []
	if not tree:
		return {"stat_modifiers": stat_mods, "special_effects": effects}
	var unlocked: Array = get_unlocked_passives(character_id) + extra
	for i in range(tree.nodes.size()):
		var node: PassiveNodeData = tree.nodes[i]
		if node and unlocked.has(node.id):
			stat_mods.append_array(node.stat_modifiers)
			if not node.special_effect_id.is_empty():
				effects.append(node.special_effect_id)
	return {"stat_modifiers": stat_mods, "special_effects": effects}


# === Character Vitals (HP/MP) ===

## Initialize vitals for a character (sets current HP/MP to max).
## Called when character joins roster or on new game.
## Requires PassiveTreeData (caller must look it up since Party can't reference autoloads).
func initialize_vitals(character_id: String, tree: PassiveTreeData = null) -> void:
	if not roster.has(character_id):
		return
	var max_hp: int = get_max_hp(character_id, tree)
	var max_mp: int = get_max_mp(character_id, tree)
	character_vitals[character_id] = {
		"current_hp": max_hp,
		"current_mp": max_mp
	}


## Get current HP for a character (returns max if not initialized).
func get_current_hp(character_id: String) -> int:
	if not character_vitals.has(character_id):
		return 0
	return character_vitals[character_id].get("current_hp", 0)


## Get current MP for a character (returns max if not initialized).
func get_current_mp(character_id: String) -> int:
	if not character_vitals.has(character_id):
		return 0
	return character_vitals[character_id].get("current_mp", 0)


## Set current HP (clamped to 0-max).
## Requires PassiveTreeData for max HP calculation.
func set_current_hp(character_id: String, value: int, tree: PassiveTreeData = null) -> void:
	if not character_vitals.has(character_id):
		initialize_vitals(character_id, tree)
	var max_hp: int = get_max_hp(character_id, tree)
	character_vitals[character_id]["current_hp"] = clampi(value, 0, max_hp)
	vitals_changed.emit(character_id)


## Set current MP (clamped to 0-max).
## Requires PassiveTreeData for max MP calculation.
func set_current_mp(character_id: String, value: int, tree: PassiveTreeData = null) -> void:
	if not character_vitals.has(character_id):
		initialize_vitals(character_id, tree)
	var max_mp: int = get_max_mp(character_id, tree)
	character_vitals[character_id]["current_mp"] = clampi(value, 0, max_mp)
	vitals_changed.emit(character_id)


## Heal a character (add HP and/or MP, clamped to max).
## Does nothing if the character is dead (0 HP) — use set_current_hp() directly to revive.
## Requires PassiveTreeData for max HP/MP calculation.
func heal_character(character_id: String, hp_amount: int, mp_amount: int, tree: PassiveTreeData = null) -> void:
	if not character_vitals.has(character_id):
		initialize_vitals(character_id, tree)

	var current_hp: int = get_current_hp(character_id)
	if current_hp <= 0:
		return

	var current_mp: int = get_current_mp(character_id)

	set_current_hp(character_id, current_hp + hp_amount, tree)
	set_current_mp(character_id, current_mp + mp_amount, tree)


## Get computed max HP (base + equipment + passives).
## Requires PassiveTreeData (caller must look it up since Party can't reference autoloads).
func get_max_hp(character_id: String, tree: PassiveTreeData = null) -> int:
	if not roster.has(character_id):
		return 0

	var char_data: CharacterData = roster[character_id]
	var inv: GridInventory = grid_inventories.get(character_id)

	# Base HP from character
	var hp_flat: float = float(char_data.max_hp)
	var hp_pct: float = 0.0

	# Equipment bonuses
	if inv:
		var computed: Dictionary = inv.get_computed_stats()
		var equip_stats: Dictionary = computed.get("stats", {})
		hp_flat += equip_stats.get(Enums.Stat.MAX_HP, 0.0)

	# Passive bonuses
	if tree:
		var passive_bonuses: Dictionary = get_passive_bonuses(character_id, tree)
		var passive_mods: Array = passive_bonuses.get("stat_modifiers", [])
		for i in range(passive_mods.size()):
			var mod: StatModifier = passive_mods[i]
			if mod.stat == Enums.Stat.MAX_HP:
				if mod.modifier_type == Enums.ModifierType.FLAT:
					hp_flat += mod.value
				else:
					hp_pct += mod.value

	return int(hp_flat * (1.0 + hp_pct / 100.0))


## Returns display names for the current squad members.
func get_squad_display_names() -> Array[String]:
	var names: Array[String] = []
	for char_id: String in squad:
		var char_data: CharacterData = roster.get(char_id)
		if char_data:
			names.append(char_data.display_name)
	return names


## Count all Spatial Runes available in the entire party (all inventories + store).
func count_runes() -> int:
	var count := 0
	for char_id: String in grid_inventories:
		var inv: GridInventory = grid_inventories[char_id]
		for placed in inv.placed_items:
			if placed.item_data.id == Constants.SPATIAL_RUNE_ITEM_ID:
				count += 1
	for item in get_store():
		if item.id == Constants.SPATIAL_RUNE_ITEM_ID:
			count += 1
	return count


## Consume `count` Spatial Runes from the party pool (inventories first, then the store).
## Returns false (and consumes nothing) if fewer than `count` runes are available.
func consume_runes(count: int) -> bool:
	if count_runes() < count:
		return false

	var remaining := count

	for char_id: String in grid_inventories:
		if remaining <= 0:
			break
		var inv: GridInventory = grid_inventories[char_id]
		var to_remove: Array = []
		for placed in inv.placed_items:
			if remaining <= 0:
				break
			if placed.item_data.id == Constants.SPATIAL_RUNE_ITEM_ID:
				to_remove.append(placed)
				remaining -= 1
		for placed in to_remove:
			inv.remove_item(placed)

	var store: Array = get_store()
	var i: int = store.size() - 1
	while i >= 0 and remaining > 0:
		if store[i].id == Constants.SPATIAL_RUNE_ITEM_ID:
			store.remove_at(i)
			remaining -= 1
		i -= 1

	return true


## Get computed max MP (base + equipment + passives).
## Requires PassiveTreeData (caller must look it up since Party can't reference autoloads).
func get_max_mp(character_id: String, tree: PassiveTreeData = null) -> int:
	if not roster.has(character_id):
		return 0

	var char_data: CharacterData = roster[character_id]
	var inv: GridInventory = grid_inventories.get(character_id)

	# Base MP from character
	var mp_flat: float = float(char_data.max_mp)
	var mp_pct: float = 0.0

	# Equipment bonuses
	if inv:
		var computed: Dictionary = inv.get_computed_stats()
		var equip_stats: Dictionary = computed.get("stats", {})
		mp_flat += equip_stats.get(Enums.Stat.MAX_MP, 0.0)

	# Passive bonuses
	if tree:
		var passive_bonuses: Dictionary = get_passive_bonuses(character_id, tree)
		var passive_mods: Array = passive_bonuses.get("stat_modifiers", [])
		for i in range(passive_mods.size()):
			var mod: StatModifier = passive_mods[i]
			if mod.stat == Enums.Stat.MAX_MP:
				if mod.modifier_type == Enums.ModifierType.FLAT:
					mp_flat += mod.value
				else:
					mp_pct += mod.value

	return int(mp_flat * (1.0 + mp_pct / 100.0))
