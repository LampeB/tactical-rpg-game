class_name HeroSheet
extends RefCounted
## Everything the "All stats" page tells about a hero: each number, what it does,
## and what it is made of.


## One number of the sheet.
class Line:
	var name: String
	var value: String
	## What it does in a fight.
	var about: String
	## What it is made of: [where it comes from, how much]. An effect told in words
	## has "" for how much.
	var sources: Array[PackedStringArray] = []
	## The first line of a group.
	var starts_group: bool = false


const _PERCENT_STATS: Array[Enums.Stat] = [Enums.Stat.CRITICAL_RATE, Enums.Stat.CRITICAL_DAMAGE,
	Enums.Stat.PHYSICAL_DEFENSE, Enums.Stat.MAGICAL_DEFENSE]

var _hero: CharacterData
var _entity: CombatEntity
var _items: Array = []  ## placed items
var _inventory: GridInventory
var _passives: Array[PassiveNodeData] = []


## No line when the hero is not in the party.
static func make(character_id: String) -> Array[Line]:
	var entity: CombatEntity = HeroStats.entity_of(character_id)
	if entity == null:
		return []
	return HeroSheet.new()._make_lines(character_id, entity)


func _make_lines(character_id: String, entity: CombatEntity) -> Array[Line]:
	var party: Party = GameManager.party
	_entity = entity
	_hero = party.roster[character_id]
	_inventory = party.grid_inventories.get(character_id)
	_items = _inventory.get_all_placed_items() if _inventory else []
	var learnt: Array = party.get_unlocked_passives(character_id)
	for node in PassiveTreeDatabase.get_passive_tree().nodes:
		if node and node.id in learnt:
			_passives.append(node)
	var lines: Array[Line] = _make_attack()
	lines.append_array(_make_defense())
	lines.append_array(_make_rest())
	return lines


func _make_attack() -> Array[Line]:
	return [
		_first(_make_stat("Physical attack", Enums.Stat.PHYSICAL_ATTACK,
			"Added to the power of the weapon in every physical hit.")),
		_make_power("Weapon power", _entity.get_total_weapon_physical_power(), "base_power",
			"Physical strength of the weapons in the backpack."),
		_make_stat("Magical attack", Enums.Stat.MAGICAL_ATTACK,
			"Added to the magic power of the weapon in every spell and magical hit."),
		_make_power("Magic power", _entity.get_total_weapon_magical_power(), "magical_power",
			"Magical strength of the weapons in the backpack."),
		_make_critical_chance(),
		_make_critical_damage(),
	]


func _make_defense() -> Array[Line]:
	return [
		_first(_make_pool("Health", Enums.Stat.MAX_HP, _entity.max_hp, "At 0, the hero falls.")),
		_make_stat("Physical defense", Enums.Stat.PHYSICAL_DEFENSE,
			"Part of every physical hit that is taken off, up to 100%."),
		_make_stat("Magical defense", Enums.Stat.MAGICAL_DEFENSE,
			"Part of every magical hit that is taken off, up to 100%."),
		_make_block("Armor", _entity.base_armor, "granted_armor",
			"Stops this much physical damage each turn, before health."),
		_make_block("Spirit shield", _entity.base_spirit_shield, "granted_spirit_shield",
			"Stops this much magical damage each turn, before health."),
	]


func _make_rest() -> Array[Line]:
	return [
		_first(_make_pool("Mana", Enums.Stat.MAX_MP, _entity.max_mp, "Spent by the spells.")),
		_make_stat("Speed", Enums.Stat.SPEED, "The faster the hero, the more often they play."),
		_make_stat("Luck", Enums.Stat.LUCK, "Each point adds 0.1% to the critical chance."),
		_make_effects(),
	]


# ---------------------------------------------------------------------------
# Lines
# ---------------------------------------------------------------------------

func _make(name: String, value: String, about: String) -> Line:
	var line := Line.new()
	line.name = name
	line.value = value
	line.about = about
	return line


func _first(line: Line) -> Line:
	line.starts_group = true
	return line


func _make_stat(name: String, stat: Enums.Stat, about: String) -> Line:
	var unit: String = "%" if stat in _PERCENT_STATS else ""
	var shown: int = int(_entity.get_effective_stat(stat))
	if stat in [Enums.Stat.PHYSICAL_DEFENSE, Enums.Stat.MAGICAL_DEFENSE]:
		shown = mini(shown, 100)
	var line: Line = _make(name, "%d%s" % [shown, unit], about)
	_add_base(line, int(_hero.get_base_stat(stat)), unit)
	_add_modifiers(line, stat, unit)
	return line


## Health or mana.
func _make_pool(name: String, stat: Enums.Stat, maximum: int, about: String) -> Line:
	var line: Line = _make(name, str(maximum), about)
	_add_base(line, _hero.max_hp if stat == Enums.Stat.MAX_HP else _hero.max_mp, "")
	_add_modifiers(line, stat, "")
	return line


func _make_critical_chance() -> Line:
	var line: Line = _make("Critical chance", "%d%%" % roundi(HeroStats.critical_chance(_entity)),
		"Chance for a hit to be critical, %d%% at most." % int(Constants.MAX_CRITICAL_RATE * 100.0))
	_add_base(line, int(Constants.BASE_CRITICAL_RATE * 100.0), "%")
	var luck: float = _entity.get_effective_stat(Enums.Stat.LUCK) * Constants.LUCK_CRIT_SCALING * 100.0
	if luck > 0.0:
		line.sources.append(PackedStringArray(["Luck", "+%.1f%%" % luck]))
	_add_modifiers(line, Enums.Stat.CRITICAL_RATE, "%")
	return line


func _make_critical_damage() -> Line:
	var value: float = Constants.BASE_CRITICAL_DAMAGE * 100.0 \
		+ _entity.get_effective_stat(Enums.Stat.CRITICAL_DAMAGE)
	var line: Line = _make("Critical damage", "%d%%" % int(value),
		"Damage of a critical hit, compared with a normal one.")
	_add_base(line, int(Constants.BASE_CRITICAL_DAMAGE * 100.0), "%")
	_add_modifiers(line, Enums.Stat.CRITICAL_DAMAGE, "%")
	return line


## `property` of ItemData, summed over the weapons.
func _make_power(name: String, total: int, property: String, about: String) -> Line:
	var line: Line = _make(name, str(total), about)
	for placed in _items:
		if placed.item_data.item_type == Enums.ItemType.ACTIVE_TOOL:
			_add_amount(line, placed.item_data.display_name, placed.item_data.get(property))
	return line


## `property` of ItemData, summed over everything worn.
func _make_block(name: String, total: int, property: String, about: String) -> Line:
	var line: Line = _make(name, str(total), about)
	for placed in _items:
		_add_amount(line, placed.item_data.display_name, placed.item_data.get(property))
	return line


# ---------------------------------------------------------------------------
# Where a number comes from
# ---------------------------------------------------------------------------

func _add_base(line: Line, value: int, unit: String) -> void:
	line.sources.append(PackedStringArray(["To begin with", "%d%s" % [value, unit]]))


func _add_amount(line: Line, from: String, amount: int) -> void:
	if amount != 0:
		line.sources.append(PackedStringArray([from, "%+d" % amount]))


## Items, the gems linked to them, then passives.
func _add_modifiers(line: Line, stat: Enums.Stat, unit: String) -> void:
	for placed in _items:
		var item: ItemData = placed.item_data
		_add_modifier_list(line, item.display_name, item.stat_modifiers, stat, unit)
		if not item.is_modifiable():
			continue
		for gem in _inventory.get_modifiers_affecting(placed):
			_add_modifier_list(line, "%s, on %s" % [gem.item_data.display_name, item.display_name],
				gem.item_data.modifier_bonuses, stat, unit)
		var state: ToolModifierState = _entity.tool_modifier_states.get(placed)
		if state and state.aggregate_stats.has(stat):
			line.sources.append(PackedStringArray(["Gems on %s" % item.display_name,
				_format(state.aggregate_stats[stat], unit)]))
	for node in _passives:
		_add_modifier_list(line, node.display_name, node.stat_modifiers, stat, unit, "% of all")


## `share` is the unit of a percent bonus: one from an item counts on what the gear
## gives, one from a passive on the whole stat.
func _add_modifier_list(line: Line, from: String, modifiers: Array, stat: Enums.Stat, unit: String,
		share: String = "% of the gear") -> void:
	for modifier in modifiers:
		if modifier is StatModifier and modifier.stat == stat and modifier.value != 0.0:
			var is_share: bool = modifier.modifier_type == Enums.ModifierType.PERCENT
			line.sources.append(PackedStringArray([from,
				_format(modifier.value, share if is_share else unit)]))


func _format(value: float, unit: String) -> String:
	return ("%+d%s" if is_equal_approx(value, roundf(value)) else "%+.1f%s") % [value, unit]


# ---------------------------------------------------------------------------
# Effects
# ---------------------------------------------------------------------------

func _make_effects() -> Line:
	var line: Line = _make("Effects", "", "What the gear and the passives do on their own.")
	for placed in _items:
		var item: ItemData = placed.item_data
		if item.item_type == Enums.ItemType.ACTIVE_TOOL:
			for effect in _weapon_effects(placed):
				_add_effect(line, item.display_name, effect)
		for effect_id in item.granted_effects:
			_add_effect(line, item.display_name, PassiveEffects.get_description(effect_id))
	for node in _passives:
		if not node.special_effect_id.is_empty():
			_add_effect(line, node.display_name, PassiveEffects.get_description(node.special_effect_id))
	line.value = str(line.sources.size()) if not line.sources.is_empty() else "None"
	return line


func _add_effect(line: Line, from: String, effect: String) -> void:
	if not effect.is_empty():
		line.sources.append(PackedStringArray(["%s: %s" % [from, effect], ""]))


## Only what a fight does: of the healing and of the extra hits, the best weapon alone
## counts.
func _weapon_effects(placed: GridInventory.PlacedItem) -> PackedStringArray:
	var item: ItemData = placed.item_data
	var state: ToolModifierState = _entity.tool_modifier_states.get(placed)
	var effects: PackedStringArray = []
	if _is_best(placed, "innate_lifesteal_percent"):
		effects.append("heals %d%% of the damage dealt" % roundi(item.innate_lifesteal_percent * 100.0))
	if _is_best(placed, "on_kill_heal_percent"):
		effects.append("heals %d%% of health on a kill" % roundi(item.on_kill_heal_percent * 100.0))
	if item.innate_force_aoe or (state and state.force_aoe):
		effects.append("hits every enemy")
	if _is_best(placed, "extra_hit_count"):
		effects.append("%d more hit%s" % [item.extra_hit_count, "" if item.extra_hit_count == 1 else "s"])
	if state and state == _entity.get_primary_tool_modifier_state():
		effects.append_array(_first_weapon_effects(state))
	return effects


## A fight reads these on the first weapon of the backpack only.
func _first_weapon_effects(state: ToolModifierState) -> PackedStringArray:
	var effects: PackedStringArray = []
	for proc in state.status_procs:
		effects.append("%d%% chance of %s" % [
			roundi(proc.chance * 100.0), Enums.get_status_effect_name(proc.type)])
	if state.hp_cost_per_attack > 0:
		effects.append("costs %d health per attack" % state.hp_cost_per_attack)
	return effects


## Whether this weapon is the first with the highest `property`, above 0.
func _is_best(placed: GridInventory.PlacedItem, property: String) -> bool:
	var best: GridInventory.PlacedItem = null
	var highest: float = 0.0
	for other in _items:
		if other.item_data.item_type == Enums.ItemType.ACTIVE_TOOL and other.item_data.get(property) > highest:
			highest = other.item_data.get(property)
			best = other
	return best == placed
