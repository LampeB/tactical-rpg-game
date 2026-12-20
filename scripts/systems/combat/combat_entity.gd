class_name CombatEntity
extends RefCounted
## Runtime state for a single entity (character or enemy) during combat.

var entity_name: String = ""
var is_player: bool = false

# Base data references
var character_data: CharacterData  ## Set for player entities
var enemy_data: EnemyData          ## Set for enemy entities
var grid_inventory: GridInventory  ## Equipment bonuses (player only)
var tool_modifier_states: Dictionary = {}  ## PlacedItem -> ToolModifierState (cached)

# Passive skill tree bonuses (player only)
var passive_stat_modifiers: Array[StatModifier] = []
var passive_special_effects: Array[String] = []

# Runtime combat state
var current_hp: int = 0
var max_hp: int = 0
var current_mp: int = 0
var max_mp: int = 0
var shield_hp: int = 0  ## Absorbs damage before HP (from start_shield / on-kill passives)
var physical_armor: int = 0   ## Absorbs physical damage, resets each turn from equipment
var spirit_shield: int = 0    ## Absorbs magical damage, resets each turn from equipment
var base_armor: int = 0       ## Total armor granted by equipment (reset target)
var base_spirit_shield: int = 0  ## Total spirit shield granted by equipment (reset target)
var is_defending: bool = false
var is_dead: bool = false
var auto_revive_used: bool = false
var first_hit_evasion_used: bool = false

# Status effects: Array of {data: StatusEffectData, remaining_turns: int, stacks: int}
var status_effects: Array = []

# Gem-based status effects: Array of StatusEffect (Burn, Poisoned, Chilled, Shocked)
var active_gem_status_effects: Array[StatusEffect] = []

# Element points from equipped gems (player only)
var element_points: Dictionary = {}

# Skill cooldowns: skill_id -> turns remaining
var cooldowns: Dictionary = {}

# Turn timing (ATB-style): lower = acts sooner. Decreases by (100 / speed) per tick
var time_until_turn: float = 0.0

## Dungeon-run modifiers applied by shrine rooms.
## Keys: "atk_mult", "def_mult" (float multipliers, default 1.0).
## Only applied to player entities.
var dungeon_modifiers: Dictionary = {}


static func from_character(
	char_data: CharacterData,
	inv: GridInventory,
	passive_bonuses: Dictionary = {},
	starting_hp: int = -1,  ## -1 means use max_hp
	starting_mp: int = -1   ## -1 means use max_mp
) -> CombatEntity:
	var entity: CombatEntity = CombatEntity.new()
	entity.entity_name = char_data.display_name
	entity.is_player = true
	entity.character_data = char_data
	entity.grid_inventory = inv

	# Store passive bonuses
	entity.passive_stat_modifiers.assign(passive_bonuses.get("stat_modifiers", []))
	entity.passive_special_effects.assign(passive_bonuses.get("special_effects", []))

	# Get equipment stats and tool modifier states
	var computed: Dictionary = inv.get_computed_stats() if inv else {"stats": {}, "tool_states": {}}
	var equip_stats: Dictionary = computed.get("stats", {})
	entity.tool_modifier_states = computed.get("tool_states", {})

	# Merge granted_effects from equipped items into passive_special_effects
	if inv:
		var placed_items: Array = inv.get_all_placed_items()
		for pi_idx in range(placed_items.size()):
			var placed: GridInventory.PlacedItem = placed_items[pi_idx]
			for eff in placed.item_data.granted_effects:
				if eff not in entity.passive_special_effects:
					entity.passive_special_effects.append(eff)

	# Compute element points from equipped gems
	if inv:
		entity.element_points = inv.get_element_points()

	# Compute max HP/MP: base + equipment + passive flat + passive percent
	var hp_flat: float = float(char_data.max_hp) + equip_stats.get(Enums.Stat.MAX_HP, 0.0)
	var mp_flat: float = float(char_data.max_mp) + equip_stats.get(Enums.Stat.MAX_MP, 0.0)
	var hp_pct: float = 0.0
	var mp_pct: float = 0.0

	for i in range(entity.passive_stat_modifiers.size()):
		var mod: StatModifier = entity.passive_stat_modifiers[i]
		if mod.stat == Enums.Stat.MAX_HP:
			if mod.modifier_type == Enums.ModifierType.FLAT:
				hp_flat += mod.value
			else:
				hp_pct += mod.value
		elif mod.stat == Enums.Stat.MAX_MP:
			if mod.modifier_type == Enums.ModifierType.FLAT:
				mp_flat += mod.value
			else:
				mp_pct += mod.value

	entity.max_hp = int(hp_flat * (1.0 + hp_pct / 100.0))
	entity.max_mp = int(mp_flat * (1.0 + mp_pct / 100.0))

	# Set current HP/MP: use provided values if >= 0, else default to max
	entity.current_hp = starting_hp if starting_hp >= 0 else entity.max_hp
	entity.current_mp = starting_mp if starting_mp >= 0 else entity.max_mp

	# Compute base armor and spirit shield from equipment
	if inv:
		var placed_items: Array = inv.get_all_placed_items()
		for eq_i in range(placed_items.size()):
			var placed: GridInventory.PlacedItem = placed_items[eq_i]
			entity.base_armor += placed.item_data.granted_armor
			entity.base_spirit_shield += placed.item_data.granted_spirit_shield
	entity.physical_armor = entity.base_armor
	entity.spirit_shield = entity.base_spirit_shield

	# A character entering battle with 0 HP is considered already dead
	if entity.current_hp <= 0:
		entity.current_hp = 0
		entity.is_dead = true

	return entity


static func from_enemy(e_data: EnemyData) -> CombatEntity:
	var entity: CombatEntity = CombatEntity.new()
	entity.entity_name = e_data.display_name
	entity.is_player = false
	entity.enemy_data = e_data
	entity.max_hp = e_data.max_hp
	entity.max_mp = 0
	entity.current_hp = entity.max_hp
	entity.current_mp = 0
	entity.base_armor = e_data.granted_armor
	entity.base_spirit_shield = e_data.granted_spirit_shield
	entity.physical_armor = entity.base_armor
	entity.spirit_shield = entity.base_spirit_shield
	return entity


func get_effective_stat(stat: Enums.Stat) -> float:
	var base: float = 0.0
	if is_player and character_data:
		base = float(character_data.get_base_stat(stat))
	elif not is_player and enemy_data:
		base = float(enemy_data.get_base_stat(stat))

	# Equipment bonuses (player only)
	if is_player and grid_inventory:
		var computed: Dictionary = grid_inventory.get_computed_stats()
		var equip_stats: Dictionary = computed.get("stats", {})
		base += equip_stats.get(stat, 0.0)

	# Passive skill tree bonuses (player only) — flat first, then percent
	if is_player:
		var pct_bonus: float = 0.0
		for i in range(passive_stat_modifiers.size()):
			var mod: StatModifier = passive_stat_modifiers[i]
			if mod.stat == stat:
				if mod.modifier_type == Enums.ModifierType.FLAT:
					base += mod.value
				elif mod.modifier_type == Enums.ModifierType.PERCENT:
					pct_bonus += mod.value
		if pct_bonus != 0.0:
			base *= (1.0 + pct_bonus / 100.0)

	# Status effect modifiers
	for se in status_effects:
		var se_data: StatusEffectData = se.data
		for se_mod in se_data.stat_modifiers:
			if se_mod is StatModifier and se_mod.stat == stat:
				if se_mod.modifier_type == Enums.ModifierType.FLAT:
					base += se_mod.value * se.stacks
				elif se_mod.modifier_type == Enums.ModifierType.PERCENT:
					base *= (1.0 + se_mod.value / 100.0 * se.stacks)

	# Speed multiplier from status effects
	if stat == Enums.Stat.SPEED:
		for spd_effect in status_effects:
			var spd_data: StatusEffectData = spd_effect.data
			if spd_data.speed_multiplier != 1.0:
				base *= spd_data.speed_multiplier

	# Gem-based status effect modifiers (Chilled reduces speed)
	for gi in range(active_gem_status_effects.size()):
		var gem_effect: StatusEffect = active_gem_status_effects[gi]
		if gem_effect.stat_modifier and gem_effect.stat_modifier.stat == stat:
			if gem_effect.stat_modifier.modifier_type == Enums.ModifierType.FLAT:
				base += gem_effect.stat_modifier.value
			elif gem_effect.stat_modifier.modifier_type == Enums.ModifierType.PERCENT:
				base *= (1.0 + gem_effect.stat_modifier.value / 100.0)

	# Dungeon shrine modifiers (player entities only).
	if is_player and not dungeon_modifiers.is_empty():
		match stat:
			Enums.Stat.PHYSICAL_ATTACK, Enums.Stat.MAGICAL_ATTACK:
				base *= dungeon_modifiers.get("atk_mult", 1.0)
			Enums.Stat.PHYSICAL_DEFENSE, Enums.Stat.MAGICAL_DEFENSE:
				base *= dungeon_modifiers.get("def_mult", 1.0)

	return maxf(base, 0.0)


func has_passive_effect(effect_id: String) -> bool:
	return PassiveEffects.has_effect(passive_special_effects, effect_id)


const _MULTI_STRIKE_NAMES: Array[String] = ["", "", "Dual Strike", "Triple Strike", "Quadruple Strike"]
const _MULTI_STRIKE_DESCS: Array[String] = ["", "", "Strike with both weapons.", "Strike with all three weapons.", "Strike with all four weapons."]

func get_available_skills() -> Array:
	var skills: Array = []
	if is_player and character_data:
		# 1. Innate character skills
		for innate_skill in character_data.innate_skills:
			if innate_skill is SkillData:
				skills.append(innate_skill)
		# 2. Element-point unlocked skills (from equipped gems)
		var unlocked: Array[SkillData] = ElementSkillSystem.get_unlocked_skills(element_points)
		for elem_skill in unlocked:
			if elem_skill not in skills:
				skills.append(elem_skill)
		# 3. Multi-strike skill (auto-generated if 2+ weapons equipped)
		var weapons: Array = get_equipped_weapons()
		if weapons.size() >= 2:
			var ms := _create_multi_strike_skill(weapons.size())
			skills.insert(0, ms)  # Put at top of list
	elif not is_player and enemy_data:
		for enemy_skill in enemy_data.skills:
			if enemy_skill is SkillData:
				skills.append(enemy_skill)
	return skills


func _create_multi_strike_skill(weapon_count: int) -> SkillData:
	var idx: int = mini(weapon_count, 4)
	var skill := SkillData.new()
	skill.id = "multi_strike_%d" % idx
	skill.display_name = _MULTI_STRIKE_NAMES[idx]
	skill.description = _MULTI_STRIKE_DESCS[idx]
	skill.mp_cost = 0
	skill.target_type = Enums.TargetType.SINGLE_ENEMY
	skill.usage = Enums.SkillUsage.COMBAT
	skill.physical_scaling = 0.8
	skill.magical_scaling = 0.8
	# Store weapon count as metadata for battle.gd to read
	skill.set_meta("multi_strike_count", weapon_count)
	return skill


func has_force_aoe() -> bool:
	## Returns true if any equipped tool has force_aoe from gem modifiers.
	for key in tool_modifier_states:
		var state: ToolModifierState = tool_modifier_states[key]
		if state.force_aoe:
			return true
	return false


func has_innate_force_aoe() -> bool:
	## Returns true if any equipped ACTIVE_TOOL has innate_force_aoe.
	if not is_player or not grid_inventory:
		return false
	var placed_items: Array = grid_inventory.get_all_placed_items()
	for i in range(placed_items.size()):
		var placed: GridInventory.PlacedItem = placed_items[i]
		if placed.item_data.item_type == Enums.ItemType.ACTIVE_TOOL and placed.item_data.innate_force_aoe:
			return true
	return false


func get_item_lifesteal_percent() -> float:
	## Returns the highest innate_lifesteal_percent from equipped ACTIVE_TOOLs.
	if not is_player or not grid_inventory:
		return 0.0
	var best: float = 0.0
	var placed_items: Array = grid_inventory.get_all_placed_items()
	for i in range(placed_items.size()):
		var placed: GridInventory.PlacedItem = placed_items[i]
		if placed.item_data.item_type == Enums.ItemType.ACTIVE_TOOL:
			best = maxf(best, placed.item_data.innate_lifesteal_percent)
	return best


func get_extra_hit_count() -> int:
	## Returns the max extra_hit_count across equipped ACTIVE_TOOLs.
	if not is_player or not grid_inventory:
		return 0
	var best: int = 0
	var placed_items: Array = grid_inventory.get_all_placed_items()
	for i in range(placed_items.size()):
		var placed: GridInventory.PlacedItem = placed_items[i]
		if placed.item_data.item_type == Enums.ItemType.ACTIVE_TOOL and placed.item_data.extra_hit_count > best:
			best = placed.item_data.extra_hit_count
	return best


func get_extra_hit_damage_fraction() -> float:
	## Returns the extra_hit_damage_fraction from the weapon with the most extra hits.
	if not is_player or not grid_inventory:
		return 0.0
	var best_count: int = 0
	var fraction: float = 0.5
	var placed_items: Array = grid_inventory.get_all_placed_items()
	for i in range(placed_items.size()):
		var placed: GridInventory.PlacedItem = placed_items[i]
		if placed.item_data.item_type == Enums.ItemType.ACTIVE_TOOL and placed.item_data.extra_hit_count > best_count:
			best_count = placed.item_data.extra_hit_count
			fraction = placed.item_data.extra_hit_damage_fraction
	return fraction


func get_on_kill_heal_percent() -> float:
	## Returns the highest on_kill_heal_percent from equipped ACTIVE_TOOLs.
	if not is_player or not grid_inventory:
		return 0.0
	var best: float = 0.0
	var placed_items: Array = grid_inventory.get_all_placed_items()
	for i in range(placed_items.size()):
		var placed: GridInventory.PlacedItem = placed_items[i]
		if placed.item_data.item_type == Enums.ItemType.ACTIVE_TOOL:
			best = maxf(best, placed.item_data.on_kill_heal_percent)
	return best


func get_primary_tool_modifier_state() -> ToolModifierState:
	## Returns the ToolModifierState for the primary weapon (first ACTIVE_TOOL).
	if not is_player or not grid_inventory:
		return null

	var placed_items: Array = grid_inventory.get_all_placed_items()
	for i in range(placed_items.size()):
		var placed: GridInventory.PlacedItem = placed_items[i]
		if placed.item_data.item_type == Enums.ItemType.ACTIVE_TOOL:
			return tool_modifier_states.get(placed, null)

	return null


func get_equipped_weapons() -> Array:
	## Returns all equipped ACTIVE_TOOL ItemData.
	var weapons: Array = []
	if not grid_inventory:
		return weapons
	var placed_items: Array = grid_inventory.get_all_placed_items()
	for i in range(placed_items.size()):
		var placed: GridInventory.PlacedItem = placed_items[i]
		if placed.item_data.item_type == Enums.ItemType.ACTIVE_TOOL:
			weapons.append(placed.item_data)
	return weapons


func get_total_weapon_physical_power() -> int:
	## Sums base_power from ALL equipped active tools.
	if not is_player or not grid_inventory:
		return 0
	var total: int = 0
	var placed_items: Array = grid_inventory.get_all_placed_items()
	for i in range(placed_items.size()):
		var placed: GridInventory.PlacedItem = placed_items[i]
		if placed.item_data.item_type == Enums.ItemType.ACTIVE_TOOL:
			total += placed.item_data.base_power
	return total


func get_total_weapon_magical_power() -> int:
	## Sums magical_power from ALL equipped active tools.
	if not is_player or not grid_inventory:
		return 0
	var total: int = 0
	var placed_items: Array = grid_inventory.get_all_placed_items()
	for i in range(placed_items.size()):
		var placed: GridInventory.PlacedItem = placed_items[i]
		if placed.item_data.item_type == Enums.ItemType.ACTIVE_TOOL:
			total += placed.item_data.magical_power
	return total


func can_use_skill(skill: SkillData) -> bool:
	if skill.use_all_mp:
		if current_mp <= 0:
			return false
	elif current_mp < skill.mp_cost:
		return false
	if cooldowns.get(skill.id, 0) > 0:
		return false
	# Check action restrictions from status effects
	for effect in status_effects:
		var data: StatusEffectData = effect.data
		if data.prevents_skills:
			return false
	return true


func can_act() -> bool:
	for effect in status_effects:
		var data: StatusEffectData = effect.data
		if data.prevents_action:
			return false
	return true


func get_damage_taken_multiplier() -> float:
	var mult: float = 1.0
	for effect in status_effects:
		var data: StatusEffectData = effect.data
		if data.damage_taken_multiplier != 1.0:
			mult *= data.damage_taken_multiplier
	return mult


func take_damage(amount: int, damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	# Type-specific block absorbs damage first
	if damage_type == Enums.DamageType.PHYSICAL and physical_armor > 0:
		if amount <= physical_armor:
			physical_armor -= amount
			return 0
		else:
			amount -= physical_armor
			physical_armor = 0
	elif damage_type == Enums.DamageType.MAGICAL and spirit_shield > 0:
		if amount <= spirit_shield:
			spirit_shield -= amount
			return 0
		else:
			amount -= spirit_shield
			spirit_shield = 0

	# Generic shield absorbs remaining damage (from passives)
	if shield_hp > 0:
		if amount <= shield_hp:
			shield_hp -= amount
			return 0
		else:
			amount -= shield_hp
			shield_hp = 0

	var actual: int = mini(amount, current_hp)
	current_hp -= actual
	if current_hp <= 0:
		current_hp = 0
		if not auto_revive_used and has_passive_effect(PassiveEffects.AUTO_REVIVE):
			auto_revive_used = true
			current_hp = maxi(int(float(max_hp) * PassiveEffects.AUTO_REVIVE_HP_PERCENT), 1)
		else:
			is_dead = true
	return actual


func reset_block() -> void:
	## Resets armor and spirit shield to equipment-granted base values at turn start.
	physical_armor = base_armor
	spirit_shield = base_spirit_shield


func heal(amount: int) -> int:
	var actual: int = mini(amount, max_hp - current_hp)
	current_hp += actual
	return actual


func spend_mp(amount: int) -> void:
	current_mp = maxi(current_mp - amount, 0)


func restore_mp(amount: int) -> int:
	var actual: int = mini(amount, max_mp - current_mp)
	current_mp += actual
	return actual


## Applies a status effect with tier override logic.
## duration_override: if > 0, overrides the effect's default duration.
## Returns: "applied", "replaced", "refreshed", "ignored", or "stacked".
func apply_status(status_data: StatusEffectData, duration_override: int = 0) -> String:
	var eff_duration: int = duration_override if duration_override > 0 else status_data.duration

	# Tier override: check for existing effect in the same group
	if status_data.effect_group != "":
		for i in range(status_effects.size()):
			var existing: Dictionary = status_effects[i]
			var existing_data: StatusEffectData = existing.data
			if existing_data.effect_group != status_data.effect_group:
				continue
			# Same group found — compare tiers
			if status_data.tier > existing_data.tier:
				# Higher tier replaces lower, regardless of duration
				status_effects[i] = {
					"data": status_data,
					"remaining_turns": eff_duration,
					"stacks": 1,
				}
				return "replaced"
			elif status_data.tier < existing_data.tier:
				# Lower tier never replaces higher
				return "ignored"
			else:
				# Same tier — keep whichever has more remaining turns
				if eff_duration > existing.remaining_turns:
					existing.remaining_turns = eff_duration
					return "refreshed"
				return "ignored"

	# Legacy path: match by exact id (for effects without effect_group)
	for effect in status_effects:
		if effect.data.id == status_data.id:
			if status_data.stackable and effect.stacks < status_data.max_stacks:
				effect.stacks += 1
				effect.remaining_turns = eff_duration
				return "stacked"
			else:
				effect.remaining_turns = eff_duration
				return "refreshed"

	# New status
	status_effects.append({
		"data": status_data,
		"remaining_turns": eff_duration,
		"stacks": 1,
	})
	return "applied"


func tick_cooldowns() -> void:
	var to_remove: Array = []
	var keys: Array = cooldowns.keys()
	for i in range(keys.size()):
		var skill_id: String = keys[i]
		cooldowns[skill_id] -= 1
		if cooldowns[skill_id] <= 0:
			to_remove.append(skill_id)
	for i in range(to_remove.size()):
		cooldowns.erase(to_remove[i])


## Gem-based status effect system (Burn, Poisoned, Chilled, Shocked)

func apply_gem_status_effect(effect_template: StatusEffect, stacks: int) -> bool:
	## Applies a gem-based status effect by adding the given number of stacks.
	## Stacks accumulate on existing effects (each stack = 1 remaining turn).

	# Check if already has this effect type — ADD stacks, don't refresh to max
	for i in range(active_gem_status_effects.size()):
		var existing: StatusEffect = active_gem_status_effects[i]
		if existing.effect_type == effect_template.effect_type:
			existing.duration_turns += stacks
			return true

	# Apply new effect with given stacks as initial duration
	var new_effect: StatusEffect = effect_template.create_instance()
	new_effect.duration_turns = stacks
	active_gem_status_effects.append(new_effect)
	return true


func process_gem_status_effects() -> void:
	## Processes all active gem-based status effects, dealing damage and decrementing duration.
	## Should be called at the start of each turn.
	var expired_indices: Array = []

	for i in range(active_gem_status_effects.size()):
		var effect: StatusEffect = active_gem_status_effects[i]

		# Apply effect based on type
		match effect.effect_type:
			Enums.StatusEffectType.BURN, Enums.StatusEffectType.POISONED:
				# Damage scales with remaining stacks, capped at max_tick_damage
				if effect.tick_damage > 0:
					var raw: int = effect.duration_turns * effect.tick_damage
					var dmg: int = raw if effect.max_tick_damage == 0 else mini(raw, effect.max_tick_damage)
					var gem_dmg_type: Enums.DamageType = Enums.DamageType.MAGICAL if effect.effect_type == Enums.StatusEffectType.BURN else Enums.DamageType.PHYSICAL
					take_damage(dmg, gem_dmg_type)

			Enums.StatusEffectType.CHILLED:
				# Speed reduction is handled in get_effective_stat()
				pass

			Enums.StatusEffectType.SHOCKED:
				# Skip turn chance is checked in battle logic
				pass

		# Decrement duration
		effect.duration_turns -= 1
		if effect.duration_turns <= 0:
			expired_indices.append(i)

	# Remove expired effects (reverse order to maintain indices)
	for i in range(expired_indices.size() - 1, -1, -1):
		var idx: int = expired_indices[i]
		active_gem_status_effects.remove_at(idx)


func has_gem_status_effect(effect_type: Enums.StatusEffectType) -> bool:
	## Returns true if the entity has the specified gem status effect active.
	for i in range(active_gem_status_effects.size()):
		var effect: StatusEffect = active_gem_status_effects[i]
		if effect.effect_type == effect_type:
			return true
	return false


func get_gem_status_effect(effect_type: Enums.StatusEffectType) -> StatusEffect:
	## Returns the gem status effect of the specified type, or null if not found.
	for i in range(active_gem_status_effects.size()):
		var effect: StatusEffect = active_gem_status_effects[i]
		if effect.effect_type == effect_type:
			return effect
	return null
