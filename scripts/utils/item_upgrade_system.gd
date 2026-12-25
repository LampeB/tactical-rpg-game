class_name ItemUpgradeSystem
extends RefCounted
## System for upgrading items by combining identical items of the same rarity.
## Example: Common Dagger + Common Dagger = Uncommon Dagger

## Check if two items can be combined for an upgrade.
static func can_upgrade(item1: ItemData, item2: ItemData) -> bool:
	if not item1 or not item2:
		return false

	# Must be same item ID
	if item1.id != item2.id:
		return false

	# The Weaver only counts the base rune: merging two would lose both
	if item1.id == Constants.SPATIAL_RUNE_ITEM_ID:
		return false

	# Must be same rarity
	if item1.rarity != item2.rarity:
		return false

	# Can't upgrade UNIQUE (max rarity)
	if item1.rarity == Enums.Rarity.UNIQUE:
		return false

	return true


## Returns the next rarity level.
static func get_next_rarity(current_rarity: Enums.Rarity) -> Enums.Rarity:
	match current_rarity:
		Enums.Rarity.COMMON:
			return Enums.Rarity.UNCOMMON
		Enums.Rarity.UNCOMMON:
			return Enums.Rarity.RARE
		Enums.Rarity.RARE:
			return Enums.Rarity.ELITE
		Enums.Rarity.ELITE:
			return Enums.Rarity.SUPERIOR
		Enums.Rarity.SUPERIOR:
			return Enums.Rarity.EPIC
		Enums.Rarity.EPIC:
			return Enums.Rarity.LEGENDARY
		Enums.Rarity.LEGENDARY:
			return Enums.Rarity.ASCENDED
		Enums.Rarity.ASCENDED:
			return Enums.Rarity.UNIQUE
		_:
			return current_rarity


## Returns the stat multiplier for the given rarity.
static func get_rarity_stat_multiplier(rarity: Enums.Rarity) -> float:
	match rarity:
		Enums.Rarity.COMMON:
			return 1.0
		Enums.Rarity.UNCOMMON:
			return 1.4
		Enums.Rarity.RARE:
			return 1.8
		Enums.Rarity.ELITE:
			return 2.2
		Enums.Rarity.SUPERIOR:
			return 2.6
		Enums.Rarity.EPIC:
			return 3.0
		Enums.Rarity.LEGENDARY:
			return 3.6
		Enums.Rarity.ASCENDED:
			return 4.2
		Enums.Rarity.UNIQUE:
			return 5.0
		_:
			return 1.0


## Creates an upgraded version of the item at the next rarity level.
## If a pre-made variant exists in the ItemDatabase, returns that instead.
static func create_upgraded_item(base_item: ItemData) -> ItemData:
	# Check if a hand-crafted next-tier variant exists (e.g. fire_gem_common → fire_gem_uncommon)
	var next_tier := _find_next_tier_variant(base_item)
	if next_tier:
		return next_tier

	var upgraded := ItemData.new()

	# Copy base properties
	upgraded.id = base_item.id
	upgraded.display_name = _get_upgraded_name(base_item)
	upgraded.description = base_item.description
	upgraded.icon = base_item.icon
	upgraded.item_type = base_item.item_type
	upgraded.category = base_item.category
	upgraded.rarity = get_next_rarity(base_item.rarity)
	upgraded.hand_slots_required = base_item.hand_slots_required
	upgraded.armor_slot = base_item.armor_slot
	upgraded.bonus_hand_slots = base_item.bonus_hand_slots
	upgraded.shape = base_item.shape
	upgraded.modifier_reach = base_item.modifier_reach
	upgraded.modifier_reach_pattern = base_item.modifier_reach_pattern.duplicate()
	upgraded.granted_skills = base_item.granted_skills.duplicate()
	upgraded.use_skill = base_item.use_skill  # For consumables

	# Upgrade numeric stats - each upgrade is 1.5x the base item
	var stat_scale := 1.5

	upgraded.base_power = roundi(base_item.base_power * stat_scale)
	upgraded.magical_power = roundi(base_item.magical_power * stat_scale)
	upgraded.base_price = roundi(base_item.base_price * stat_scale * 1.5)

	# Upgrade stat modifiers
	upgraded.stat_modifiers = []
	for i in range(base_item.stat_modifiers.size()):
		var old_mod: StatModifier = base_item.stat_modifiers[i]
		var new_mod := StatModifier.new()
		new_mod.stat = old_mod.stat
		new_mod.modifier_type = old_mod.modifier_type
		new_mod.value = old_mod.value * stat_scale
		upgraded.stat_modifiers.append(new_mod)

	# Upgrade modifier bonuses (for gems)
	upgraded.modifier_bonuses = []
	for i in range(base_item.modifier_bonuses.size()):
		var old_mod: StatModifier = base_item.modifier_bonuses[i]
		var new_mod := StatModifier.new()
		new_mod.stat = old_mod.stat
		new_mod.modifier_type = old_mod.modifier_type
		new_mod.value = old_mod.value * stat_scale
		upgraded.modifier_bonuses.append(new_mod)

	# Upgrade conditional modifier rules (for gems - deep copy and scale stat bonuses)
	upgraded.conditional_modifier_rules = []
	for i in range(base_item.conditional_modifier_rules.size()):
		var old_rule: ConditionalModifierRule = base_item.conditional_modifier_rules[i]
		var new_rule := ConditionalModifierRule.new()
		new_rule.target_weapon_type = old_rule.target_weapon_type
		new_rule.status_effect = old_rule.status_effect
		new_rule.status_effect_chance = minf(old_rule.status_effect_chance * stat_scale, 0.9)
		new_rule.granted_skills = old_rule.granted_skills.duplicate()
		new_rule.force_aoe = old_rule.force_aoe
		new_rule.hp_cost_per_attack = old_rule.hp_cost_per_attack

		# Scale stat bonuses within the rule
		new_rule.stat_bonuses = []
		for j in range(old_rule.stat_bonuses.size()):
			var old_mod: StatModifier = old_rule.stat_bonuses[j]
			var new_mod := StatModifier.new()
			new_mod.stat = old_mod.stat
			new_mod.modifier_type = old_mod.modifier_type
			new_mod.value = old_mod.value * stat_scale
			new_rule.stat_bonuses.append(new_mod)

		upgraded.conditional_modifier_rules.append(new_rule)

	return upgraded


## Returns an upgraded display name with rarity prefix.
static func _get_upgraded_name(item: ItemData) -> String:
	var next_rarity := get_next_rarity(item.rarity)
	var prefix := ""

	match next_rarity:
		Enums.Rarity.UNCOMMON:
			prefix = "Fine "
		Enums.Rarity.RARE:
			prefix = "Sharp "
		Enums.Rarity.ELITE:
			prefix = "Elite "
		Enums.Rarity.SUPERIOR:
			prefix = "Superior "
		Enums.Rarity.EPIC:
			prefix = "Epic "
		Enums.Rarity.LEGENDARY:
			prefix = "Legendary "
		Enums.Rarity.ASCENDED:
			prefix = "Ascended "
		Enums.Rarity.UNIQUE:
			prefix = "Unique "

	# Remove existing prefix if present
	var base_name := item.display_name
	var prefixes := ["Fine ", "Sharp ", "Elite ", "Superior ", "Epic ", "Legendary ", "Ascended ", "Unique "]
	for p in prefixes:
		if base_name.begins_with(p):
			base_name = base_name.substr(p.length())
			break

	return prefix + base_name


## Returns the item ID of the catalyst required to merge FROM from_rarity for the given item_type,
## or "" if no catalyst is needed (free merge).
## Consumables, materials, and blueprints always merge free.
static func requires_catalyst(from_rarity: Enums.Rarity, item_type: Enums.ItemType) -> String:
	match item_type:
		Enums.ItemType.CONSUMABLE, Enums.ItemType.MATERIAL, Enums.ItemType.BLUEPRINT:
			return ""

	var tier: String
	match from_rarity:
		Enums.Rarity.UNCOMMON: tier = "t1"
		Enums.Rarity.ELITE:    tier = "t2"
		Enums.Rarity.EPIC:     tier = "t3"
		Enums.Rarity.ASCENDED: tier = "t4"
		_: return ""

	match item_type:
		Enums.ItemType.ACTIVE_TOOL:  return "whetstone_" + tier
		Enums.ItemType.PASSIVE_GEAR: return "tailors_needle_" + tier
		Enums.ItemType.MODIFIER:     return "jewelers_orb_" + tier
		_: return ""


## Returns the display name of the required catalyst, or "" if none needed.
static func get_catalyst_name(from_rarity: Enums.Rarity, item_type: Enums.ItemType) -> String:
	var id: String = requires_catalyst(from_rarity, item_type)
	if id.is_empty():
		return ""
	if ItemDatabase.has_item(id):
		return ItemDatabase.get_item(id).display_name
	return id


## Returns true if the required catalyst is present in items (or no catalyst is needed).
static func has_catalyst(items: Array, from_rarity: Enums.Rarity, item_type: Enums.ItemType) -> bool:
	var needed: String = requires_catalyst(from_rarity, item_type)
	if needed.is_empty():
		return true
	for i in range(items.size()):
		var it: ItemData = items[i] as ItemData
		if it and it.id == needed:
			return true
	return false


## Removes one catalyst from items. Returns true on success (or when no catalyst needed).
static func consume_catalyst(items: Array, from_rarity: Enums.Rarity, item_type: Enums.ItemType) -> bool:
	var needed: String = requires_catalyst(from_rarity, item_type)
	if needed.is_empty():
		return true
	for i in range(items.size()):
		var it: ItemData = items[i] as ItemData
		if it and it.id == needed:
			items.remove_at(i)
			return true
	return false


## Returns how many of the required catalyst are in items.
## Returns -1 if no catalyst is needed for this merge (free).
static func count_catalyst(items: Array, from_rarity: Enums.Rarity, item_type: Enums.ItemType) -> int:
	var needed: String = requires_catalyst(from_rarity, item_type)
	if needed.is_empty():
		return -1
	var count: int = 0
	for i in range(items.size()):
		var it: ItemData = items[i] as ItemData
		if it and it.id == needed:
			count += 1
	return count


## Looks up a pre-made next-tier variant in the ItemDatabase by rarity suffix convention.
## e.g. "fire_gem_common" → "fire_gem_uncommon", "sword_elite" → "sword_superior"
## Also handles dynamically upgraded items whose id still has the original suffix.
static func _find_next_tier_variant(base_item: ItemData) -> ItemData:
	var all_suffixes := [
		"_common", "_uncommon", "_rare", "_elite",
		"_superior", "_epic", "_legendary", "_ascended", "_unique",
	]
	var next_suffix_map := {
		Enums.Rarity.COMMON:    "_uncommon",
		Enums.Rarity.UNCOMMON:  "_rare",
		Enums.Rarity.RARE:      "_elite",
		Enums.Rarity.ELITE:     "_superior",
		Enums.Rarity.SUPERIOR:  "_epic",
		Enums.Rarity.EPIC:      "_legendary",
		Enums.Rarity.LEGENDARY: "_ascended",
		Enums.Rarity.ASCENDED:  "_unique",
	}

	var next_suffix: String = next_suffix_map.get(base_item.rarity, "")
	if next_suffix.is_empty():
		return null

	# Strip any rarity suffix to get the base name (handles dynamic upgrades
	# where id kept the original suffix, e.g. "power_gem_common" at RARE rarity)
	var base_id := base_item.id
	for suffix in all_suffixes:
		if base_id.ends_with(suffix):
			base_id = base_id.substr(0, base_id.length() - suffix.length())
			break

	var next_id := base_id + next_suffix
	if ItemDatabase.has_item(next_id):
		return ItemDatabase.get_item(next_id)
	return null
