extends PanelContainer
## Tooltip popup showing item details on hover.

const FONT_SIZE := 15  ## Font size used for all dynamically-created labels in the tooltip
const _BARE_FONT_SIZE := 22
const _BARE_ICON_SIZE := 132
const _DEFAULT_BG := DesignTokens.SURFACE
const _DEFAULT_BORDER := DesignTokens.LINE

## When true, the tooltip stays in its layout position instead of floating,
## and wears the frame of the other panels.
var embedded: bool = false:
	set(value):
		embedded = value
		if value:
			remove_theme_stylebox_override("panel")

## Embedded on the camp (game menu): no panel, larger lettering.
var bare: bool = false:
	set(value):
		bare = value
		if value:
			_dress_for_camp()

## When true, hide_tooltip() is ignored — tooltip stays locked on current item.
var locked: bool = false

var _refusing: bool = false  ## the description tells why the item cannot go there
var _rule: CubeBrush = null  ## under the name, on the camp
## Track currently shown item to avoid redundant rebuilds (prevents flicker).
var _current_item = null
var _current_placed = null
## Track which item the merge preview was built for (prevents per-frame rebuild).
var _merge_shown_for: ItemData = null

@onready var _icon: TextureRect = $Scroll/Margin/VBox/Header/Icon
@onready var _name_label: Label = $Scroll/Margin/VBox/Header/Titles/NameLabel
@onready var _rarity_label: Label = $Scroll/Margin/VBox/Header/Titles/RarityLabel
@onready var _type_label: Label = $Scroll/Margin/VBox/Header/Titles/TypeLabel
@onready var _price_label: Label = $Scroll/Margin/VBox/Header/Titles/PriceLabel
@onready var _stats_container: VBoxContainer = $Scroll/Margin/VBox/StatsContainer
@onready var _comparison_container: VBoxContainer = $Scroll/Margin/VBox/ComparisonContainer
@onready var _modifier_section: VBoxContainer = $Scroll/Margin/VBox/ModifierSection
@onready var _modifier_list: VBoxContainer = $Scroll/Margin/VBox/ModifierSection/ModifierList
@onready var _description_label: Label = $Scroll/Margin/VBox/DescriptionLabel
@onready var _merge_separator: HSeparator = $Scroll/Margin/VBox/MergeSeparator
@onready var _merge_section: VBoxContainer = $Scroll/Margin/VBox/MergeSection
@onready var _merge_header: Label = $Scroll/Margin/VBox/MergeSection/MergeHeader
@onready var _merge_stats: VBoxContainer = $Scroll/Margin/VBox/MergeSection/MergeStats
@onready var _catalyst_label: Label = $Scroll/Margin/VBox/MergeSection/CatalystLabel


func _ready() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = _DEFAULT_BG
	style.border_color = _DEFAULT_BORDER
	style.set_border_width_all(1)
	style.content_margin_left = 8.0
	style.content_margin_top = 8.0
	style.content_margin_right = 8.0
	style.content_margin_bottom = 8.0
	add_theme_stylebox_override("panel", style)


func show_for_item(item: ItemData, placed: GridInventory.PlacedItem = null, grid_inv: GridInventory = null, screen_pos: Vector2 = Vector2.ZERO, price: int = -1, price_label: String = "Value") -> void:
	# When locked, don't replace the displayed item
	if locked:
		return
	# Skip rebuild if already showing the same item (prevents flicker)
	if _current_item == item and _current_placed == placed and visible:
		_hide_merge()
		if _refusing:
			_show_description(item)
		return
	_current_item = item
	_current_placed = placed

	# Hide merge section — will be shown by show_merge_preview() if needed
	_hide_merge()

	_show_header()
	# A floating tooltip sits next to the item: only the fixed panel shows it.
	_icon.texture = item.icon
	_icon.visible = embedded and ItemArt.has_picture(item)
	if bare:
		_play_reveal()

	# Name with rarity color
	_name_label.text = item.display_name
	var rarity_color: Color = DesignTokens.on_dark(Constants.get_rarity_color(item.rarity))
	_name_label.add_theme_color_override("font_color", rarity_color)

	# Rarity
	_rarity_label.text = Constants.RARITY_NAMES.get(item.rarity, "Common")
	_rarity_label.add_theme_color_override("font_color", rarity_color)

	# Type (with hand requirement for weapons)
	var type_text := Enums.get_item_type_name(item.item_type)
	if item.item_type == Enums.ItemType.ACTIVE_TOOL and item.hand_slots_required > 0:
		type_text += "  ·  %s" % ("1 Hand" if item.hand_slots_required == 1 else "2 Hands")
	_type_label.text = type_text
	_type_label.remove_theme_color_override("font_color")  # set by a cell for sale

	# Price (shown only when explicitly provided, e.g. in the shop)
	if price > 0:
		_price_label.text = "%s: %dg" % [price_label, price]
		_price_label.visible = true
	else:
		_price_label.visible = false

	# Stats & comparison
	_clear_container(_stats_container)
	_clear_container(_comparison_container)
	for mod in item.stat_modifiers:
		if mod is StatModifier:
			var label: Label = Label.new()
			label.text = mod.get_description()
			UIThemes.set_font_size(label, _text_size())
			_stats_container.add_child(label)

	if item.base_power > 0:
		var phys_label: Label = Label.new()
		phys_label.text = "Physical Power: %d" % item.base_power
		UIThemes.set_font_size(phys_label, _text_size())
		_stats_container.add_child(phys_label)

	if item.magical_power > 0:
		var mag_label: Label = Label.new()
		mag_label.text = "Magical Power: %d" % item.magical_power
		UIThemes.set_font_size(mag_label, _text_size())
		_stats_container.add_child(mag_label)

	# Modifier bonuses (for gems, show what they grant; for tools, show active gem bonuses)
	_modifier_section.visible = false
	_clear_container(_modifier_list)

	if item.item_type == Enums.ItemType.MODIFIER:
		# Show unconditional modifier bonuses
		if not item.modifier_bonuses.is_empty():
			_modifier_section.visible = true
			for mod in item.modifier_bonuses:
				if mod is StatModifier:
					_add_modifier_label(mod.get_description(), Color(1.0, 0.9, 0.3))

		# Show conditional rules grouped by target weapon type
		if not item.conditional_modifier_rules.is_empty():
			_modifier_section.visible = true
			for i in range(item.conditional_modifier_rules.size()):
				var rule: ConditionalModifierRule = item.conditional_modifier_rules[i]
				var weapon_type_name: String = Enums.get_weapon_type_name(rule.target_weapon_type)
				_add_header_label("When near %s:" % weapon_type_name, Color(0.8, 0.8, 1.0))

				# Stat bonuses
				for j in range(rule.stat_bonuses.size()):
					var bonus_mod: StatModifier = rule.stat_bonuses[j]
					_add_modifier_label("  " + bonus_mod.get_description(), Color(1.0, 0.9, 0.3))

				# Status effect
				if rule.status_effect:
					var effect_name: String = Enums.get_status_effect_name(rule.status_effect.effect_type)
					var chance_pct: int = int(rule.status_effect_chance * 100)
					_add_modifier_label("  %s (%d%% chance)" % [effect_name, chance_pct], Color(1.0, 0.7, 0.3))

	elif item.is_modifiable():
		if placed and grid_inv:
			_add_spells(grid_inv, placed)
		var has_innate: bool = item.innate_status_effect != null
		var modifiers: Array = grid_inv.get_modifiers_affecting(placed) if placed and grid_inv else []
		var state: ToolModifierState = grid_inv.get_tool_modifier_state(placed) if placed and grid_inv and item.item_type == Enums.ItemType.ACTIVE_TOOL else null
		var has_gem_effects: bool = not modifiers.is_empty() or (state and not state.active_modifiers.is_empty())

		# ── Innate section ───────────────────────────────────────────────────
		if has_innate:
			_modifier_section.visible = true
			if has_gem_effects:
				_add_header_label("Innate:", Color(0.6, 0.85, 1.0))
			var effect_name: String = Enums.get_status_effect_name(item.innate_status_effect.effect_type)
			var chance_pct: int = int(item.innate_status_effect_chance * 100)
			var indent: String = "  " if has_gem_effects else ""
			_add_modifier_label("%s%s: %d%%  ·  +%d stack (+%d on crit)" % [indent, effect_name, chance_pct, item.innate_status_stacks, item.innate_crit_status_stacks], Color(1.0, 0.7, 0.3))

		# ── Gem section ───────────────────────────────────────────────────────
		if has_gem_effects:
			_modifier_section.visible = true
			if has_innate:
				_add_header_label("From gems:", Color(1.0, 0.9, 0.3))

			# Unconditional stat bonuses from each gem
			for gi in range(modifiers.size()):
				var gem_placed: GridInventory.PlacedItem = modifiers[gi]
				for gem_mod in gem_placed.item_data.modifier_bonuses:
					if gem_mod is StatModifier:
						var indent: String = "  " if has_innate else ""
						_add_modifier_label("%s%s (from %s)" % [indent, gem_mod.get_description(), gem_placed.item_data.display_name], Color(1.0, 0.9, 0.3))

			if state and not state.active_modifiers.is_empty():
				var indent: String = "  " if has_innate else ""

				# Status effect from gems (read from active_modifiers, not state.status_effect_type)
				for mod_entry in state.active_modifiers:
					var rule: ConditionalModifierRule = mod_entry.get("rule")
					if rule and rule.status_effect:
						var effect_name: String = Enums.get_status_effect_name(rule.status_effect.effect_type)
						var chance_pct: int = int(rule.status_effect_chance * 100)
						_add_modifier_label("%s%s: %d%%  ·  +%d stack (+%d on crit)" % [indent, effect_name, chance_pct, rule.status_stacks, rule.status_crit_stacks], Color(1.0, 0.7, 0.3))

				# Aggregate conditional stats
				var stat_keys: Array = state.aggregate_stats.keys()
				for si in range(stat_keys.size()):
					var stat: Enums.Stat = stat_keys[si]
					var value: float = state.aggregate_stats[stat]
					var prefix: String = "+" if value >= 0 else ""
					_add_modifier_label("%s%s%d %s" % [indent, prefix, int(value), Enums.get_stat_name(stat)], Color(1.0, 0.9, 0.3))

	# Legendary effects section
	var has_legendary: bool = not item.granted_effects.is_empty() \
		or item.extra_hit_count > 0 \
		or item.innate_force_aoe \
		or item.innate_lifesteal_percent > 0.0 \
		or item.on_kill_heal_percent > 0.0
	if has_legendary:
		_modifier_section.visible = true
		var legend_color := Color(1.0, 0.84, 0.0)
		_add_header_label("Legendary Effect:", legend_color)
		for eff in item.granted_effects:
			_add_modifier_label("  " + PassiveEffects.get_description(eff), legend_color)
		if item.extra_hit_count > 0:
			var pct: int = int(item.extra_hit_damage_fraction * 100)
			_add_modifier_label("  +%d extra hit(s) at %d%% damage" % [item.extra_hit_count, pct], legend_color)
		if item.innate_force_aoe:
			_add_modifier_label("  Attacks hit all enemies", legend_color)
		if item.innate_lifesteal_percent > 0.0:
			var ls_pct: int = int(item.innate_lifesteal_percent * 100)
			_add_modifier_label("  Lifesteal: heal %d%% of damage dealt" % ls_pct, legend_color)
		if item.on_kill_heal_percent > 0.0:
			var heal_pct: int = int(item.on_kill_heal_percent * 100)
			_add_modifier_label("  On kill: heal %d%% of max HP" % heal_pct, legend_color)

	# Comparison vs equipped
	_build_comparison(item, placed, grid_inv)

	# Description
	_show_description(item)

	# Position near mouse, clamped to viewport
	_position_at(screen_pos)
	visible = true


## The spells this item makes with the gems linked to it.
func _add_spells(inventory: GridInventory, placed: GridInventory.PlacedItem) -> void:
	for assembly in SpellBook.keep_strongest(SpellBook.get_assembled_on(inventory, placed)):
		var label := Label.new()
		label.text = "Spell: %s" % assembly.recipe.skill.display_name
		label.add_theme_color_override("font_color", DesignTokens.FLAME_PALE)
		UIThemes.set_font_size(label, _text_size())
		_stats_container.add_child(label)


## Shows current item stats alongside a preview of the merged (next-rarity) result.
## Called during drag when the cursor is over a matching item (same id + rarity).
func show_merge_preview(current_item: ItemData, stash: Array, screen_pos: Vector2 = Vector2.ZERO) -> void:
	# Dedup — avoid rebuilding every frame while hovering the same match
	if _merge_shown_for == current_item and _merge_section.visible:
		return
	# Populate the main item section (resets merge section via show_for_item rebuild)
	show_for_item(current_item, null, null, screen_pos)
	_merge_shown_for = current_item

	# Build upgraded item data
	var upgraded: ItemData = ItemUpgradeSystem.create_upgraded_item(current_item)
	if not upgraded:
		return

	# Header — upgraded item name in its rarity colour
	var next_rarity_name: String = Constants.RARITY_NAMES.get(upgraded.rarity, "")
	_merge_header.text = "Merges into: %s (%s)" % [upgraded.display_name, next_rarity_name]
	_merge_header.add_theme_color_override("font_color",
		DesignTokens.on_dark(Constants.get_rarity_color(upgraded.rarity)))

	# Stat deltas — format: "Stat Name: 15 (+5)"
	_clear_container(_merge_stats)
	var cur_stats := _collect_stat_values(current_item)
	var upg_stats := _collect_stat_values(upgraded)

	if upgraded.base_power != current_item.base_power:
		_add_merge_delta("Physical Power", float(current_item.base_power), float(upgraded.base_power))
	if upgraded.magical_power != current_item.magical_power:
		_add_merge_delta("Magical Power", float(current_item.magical_power), float(upgraded.magical_power))

	var all_stats: Dictionary = {}
	for k in cur_stats:
		all_stats[k] = true
	for k in upg_stats:
		all_stats[k] = true
	for stat_key in all_stats:
		var stat: Enums.Stat = stat_key as Enums.Stat
		var cur_flat: float = cur_stats.get(stat, {}).get("flat", 0.0)
		var upg_flat: float = upg_stats.get(stat, {}).get("flat", 0.0)
		_add_merge_delta(Enums.get_stat_name(stat), cur_flat, upg_flat)

	# Catalyst requirement
	var count: int = ItemUpgradeSystem.count_catalyst(stash, current_item.rarity, current_item.item_type)
	if count < 0:
		_catalyst_label.text = "No upgrade resource needed"
		_catalyst_label.add_theme_color_override("font_color", DesignTokens.MOSS)
	else:
		var cat_name: String = ItemUpgradeSystem.get_catalyst_name(current_item.rarity, current_item.item_type)
		_catalyst_label.text = "Requires: %s  (have: %d)" % [cat_name, count]
		var cat_color: Color = DesignTokens.MOSS if count > 0 else DesignTokens.EMBER
		_catalyst_label.add_theme_color_override("font_color", cat_color)

	_merge_separator.visible = true
	_merge_section.visible = true


func _add_merge_delta(stat_name: String, current_value: float, upgraded_value: float) -> void:
	var delta: float = upgraded_value - current_value
	if absf(delta) < 0.01:
		return
	var lbl := Label.new()
	var color: Color = COLOR_UPGRADE if delta > 0.0 else COLOR_DOWNGRADE
	lbl.text = "%s: %.0f (%+.0f)" % [stat_name, upgraded_value, delta]
	UIThemes.set_font_size(lbl, _text_size())
	lbl.add_theme_color_override("font_color", color)
	_merge_stats.add_child(lbl)


## Show a tooltip for a purchasable backpack cell.
func show_for_cell_purchase(cost: int, can_afford: bool, screen_pos: Vector2) -> void:
	if locked:
		return
	_current_item = null
	_current_placed = null
	_show_header()
	_icon.visible = false
	_name_label.text = "Unlock Cell"
	_name_label.add_theme_color_override("font_color", DesignTokens.BRASS)
	_rarity_label.text = ""
	_type_label.text = "Cost: %d gold" % cost
	if can_afford:
		_type_label.add_theme_color_override("font_color", DesignTokens.MOSS)
	else:
		_type_label.add_theme_color_override("font_color", DesignTokens.EMBER)
	_price_label.visible = false
	_clear_container(_stats_container)
	_clear_container(_comparison_container)
	_modifier_section.visible = false
	_clear_container(_modifier_list)
	_description_label.text = "Left-click to purchase." if can_afford else "Not enough gold."
	_description_label.visible = true
	_merge_separator.visible = false
	_merge_section.visible = false
	_merge_shown_for = null
	_position_at(screen_pos)
	visible = true


func hide_tooltip() -> void:
	if locked:
		return
	_current_item = null
	_current_placed = null
	_merge_shown_for = null
	_merge_separator.visible = false
	_merge_section.visible = false
	if embedded:
		show_empty_state()
		return
	visible = false


## Clear all content and show a placeholder. Used in embedded mode.
func show_empty_state() -> void:
	# Forget the item, or hovering it again would skip the rebuild.
	_current_item = null
	_current_placed = null
	$Scroll/Margin/VBox/Header.visible = false
	$Scroll/Margin/VBox/HSeparator.visible = false
	if _rule:
		_rule.visible = false
	_clear_container(_stats_container)
	_clear_container(_comparison_container)
	_modifier_section.visible = false
	_clear_container(_modifier_list)
	_description_label.text = "Hover an item to see details"
	_description_label.add_theme_color_override("font_color", DesignTokens.TEXT_DIM)
	_description_label.visible = true
	_merge_separator.visible = false
	_merge_section.visible = false
	_merge_shown_for = null
	visible = true


## show_empty_state() hides the name and its line.
func _show_header() -> void:
	$Scroll/Margin/VBox/Header.visible = true
	$Scroll/Margin/VBox/HSeparator.visible = true
	if _rule:
		_rule.visible = true


func _text_size() -> int:
	return _BARE_FONT_SIZE if bare else FONT_SIZE


func _dress_for_camp() -> void:
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var lettering := Theme.new()
	lettering.default_font = CampKit.READING
	lettering.set_font("font", "Label", CampKit.READING)
	theme = lettering
	_name_label.add_theme_font_override("font", CampKit.TITLE)
	UIThemes.set_font_size(_name_label, 44)
	for label in [_rarity_label, _type_label, _price_label, _description_label]:
		UIThemes.set_font_size(label, _BARE_FONT_SIZE)
	_icon.custom_minimum_size = Vector2.ONE * _BARE_ICON_SIZE
	_rule = CubeBrush.new()
	_rule.step = 6.0
	_rule.custom_minimum_size = Vector2(0, 12)
	var line: Control = $Scroll/Margin/VBox/HSeparator
	line.add_sibling(_rule)
	line.modulate.a = 0.0


## The picture lands turning and the stroke under the name is painted again.
func _play_reveal() -> void:
	_rule.painted = 0.0
	_rule.paint(0.4)
	_icon.rotation = 0.35
	CampKit.pop(_icon, 1.35, 0.25)
	_icon.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
		.tween_property(_icon, "rotation", 0.06, 0.25)


func _show_description(item: ItemData) -> void:
	_refusing = false
	_description_label.text = item.description
	_description_label.add_theme_color_override("font_color", DesignTokens.TEXT_DIM)
	_description_label.visible = not item.description.is_empty()


func _hide_merge() -> void:
	_merge_separator.visible = false
	_merge_section.visible = false
	_merge_shown_for = null


## Says why the dragged item cannot go where the cursor is.
func show_refusal(item: ItemData, reason: String) -> void:
	if locked or (_refusing and _current_item == item and _description_label.text == reason):
		return
	show_for_item(item)
	_refusing = true
	_description_label.text = reason
	_description_label.add_theme_color_override("font_color", DesignTokens.LOSS)
	_description_label.visible = true


func _position_at(_screen_pos: Vector2) -> void:
	if embedded:
		return
	# Wait one frame for size to update, then anchor to fixed screen position
	await get_tree().process_frame
	var viewport_size: Vector2 = get_viewport_rect().size
	var tooltip_size: Vector2 = size
	# Fixed position: right side, vertically centered
	var margin: float = 16.0
	var pos: Vector2
	pos.x = viewport_size.x - tooltip_size.x - margin
	pos.y = (viewport_size.y - tooltip_size.y) / 2.0
	global_position = pos


func _clear_container(container: VBoxContainer) -> void:
	for child in container.get_children():
		child.queue_free()


func _add_header_label(text: String, color: Color) -> void:
	var label: Label = Label.new()
	label.text = text
	UIThemes.set_font_size(label, _text_size())
	label.add_theme_color_override("font_color", DesignTokens.on_dark(color))
	_modifier_list.add_child(label)


func _add_modifier_label(text: String, color: Color) -> void:
	var label: Label = Label.new()
	label.text = text
	UIThemes.set_font_size(label, _text_size())
	label.add_theme_color_override("font_color", DesignTokens.on_dark(color))
	_modifier_list.add_child(label)


# ─── Comparison vs equipped ──────────────────────────────────────────────────

const COLOR_UPGRADE := DesignTokens.MOSS
const COLOR_DOWNGRADE := DesignTokens.EMBER
const COLOR_COMPARISON_HEADER := DesignTokens.TEXT_DIM


func _build_comparison(item: ItemData, placed: GridInventory.PlacedItem, grid_inv: GridInventory) -> void:
	if not grid_inv:
		return

	# Only compare equippable items (armor and weapons)
	var is_armor := item.item_type == Enums.ItemType.PASSIVE_GEAR
	var is_weapon := item.item_type == Enums.ItemType.ACTIVE_TOOL
	if not is_armor and not is_weapon:
		return

	# Collect equipped items to compare against
	var compare_targets: Array = []  # Array of {item: ItemData, placed: PlacedItem}

	if is_armor:
		var armor_slots: Dictionary = grid_inv.get_equipped_armor_slots()
		var slot_placed: GridInventory.PlacedItem = armor_slots.get(item.armor_slot)
		if slot_placed and not (placed and slot_placed == placed):
			compare_targets.append({"item": slot_placed.item_data, "placed": slot_placed, "hand": ""})
		elif not slot_placed and not placed:
			# Stash item, empty slot → compare vs nothing
			compare_targets.append({"item": null, "placed": null, "hand": ""})
	else:
		# Weapon: collect ALL equipped weapons with hand labels (skip self)
		var hand_names: Array[String] = ["Main Hand", "Off Hand"]
		var weapon_index: int = 0
		for pi_idx in range(grid_inv.placed_items.size()):
			var pi: GridInventory.PlacedItem = grid_inv.placed_items[pi_idx]
			if pi.item_data.item_type == Enums.ItemType.ACTIVE_TOOL:
				var hand_label: String = hand_names[weapon_index] if weapon_index < hand_names.size() else "Hand %d" % (weapon_index + 1)
				weapon_index += 1
				if placed and pi == placed:
					continue
				compare_targets.append({"item": pi.item_data, "placed": pi, "hand": hand_label})
		# Stash weapon with no weapons equipped → compare vs empty
		if compare_targets.is_empty() and not placed:
			compare_targets.append({"item": null, "placed": null, "hand": ""})

	if compare_targets.is_empty():
		return

	# Show comparison for each target
	for target_idx in range(compare_targets.size()):
		var target: Dictionary = compare_targets[target_idx]
		var equipped_item: ItemData = target["item"]
		var hand: String = target.get("hand", "")
		_add_comparison_vs(item, equipped_item, hand)


func _add_comparison_vs(hovered_item: ItemData, equipped_item: ItemData, hand: String = "") -> void:
	## Add comparison labels for hovered_item vs one equipped_item (or null for empty slot).
	var hovered_stats := _collect_stat_values(hovered_item)
	var equipped_stats: Dictionary = _collect_stat_values(equipped_item) if equipped_item else {}

	# Collect all stats from both items
	var all_stats: Dictionary = {}
	for stat_key in hovered_stats:
		all_stats[stat_key] = true
	for stat_key in equipped_stats:
		all_stats[stat_key] = true

	var delta_entries: Array = []

	# Power comparisons
	var hovered_phys: int = hovered_item.base_power
	var equipped_phys: int = equipped_item.base_power if equipped_item else 0
	if hovered_phys - equipped_phys != 0:
		delta_entries.append({"name": "Phys Power", "delta": hovered_phys - equipped_phys, "is_pct": false})

	var hovered_mag: int = hovered_item.magical_power
	var equipped_mag: int = equipped_item.magical_power if equipped_item else 0
	if hovered_mag - equipped_mag != 0:
		delta_entries.append({"name": "Mag Power", "delta": hovered_mag - equipped_mag, "is_pct": false})

	# Stat modifier comparisons
	for stat_key in all_stats:
		var stat: Enums.Stat = stat_key as Enums.Stat
		var stat_name: String = Enums.get_stat_name(stat)
		var hovered_flat: float = hovered_stats.get(stat, {}).get("flat", 0.0)
		var equipped_flat: float = equipped_stats.get(stat, {}).get("flat", 0.0)
		var hovered_pct: float = hovered_stats.get(stat, {}).get("pct", 0.0)
		var equipped_pct: float = equipped_stats.get(stat, {}).get("pct", 0.0)

		var flat_delta: float = hovered_flat - equipped_flat
		var pct_delta: float = hovered_pct - equipped_pct

		if abs(flat_delta) > 0.01:
			delta_entries.append({"name": stat_name, "delta": flat_delta, "is_pct": false})
		if abs(pct_delta) > 0.01:
			delta_entries.append({"name": stat_name, "delta": pct_delta, "is_pct": true})

	if delta_entries.is_empty():
		return

	# Header
	var header_text: String
	if equipped_item:
		var rarity_name: String = Constants.RARITY_NAMES.get(equipped_item.rarity, "Common")
		if hand.is_empty():
			header_text = "vs. %s (%s):" % [equipped_item.display_name, rarity_name]
		else:
			header_text = "vs. %s (%s) [%s]:" % [equipped_item.display_name, rarity_name, hand]
	else:
		header_text = "vs. Empty Slot:"
	var header := Label.new()
	header.text = header_text
	UIThemes.set_font_size(header, _text_size())
	header.add_theme_color_override("font_color", DesignTokens.on_dark(COLOR_COMPARISON_HEADER))
	_comparison_container.add_child(header)

	# Delta labels
	for entry_idx in range(delta_entries.size()):
		var entry: Dictionary = delta_entries[entry_idx]
		var delta_val: float = entry["delta"]
		var is_pct: bool = entry["is_pct"]
		var stat_name: String = entry["name"]

		var arrow: String
		var color: Color
		if delta_val > 0:
			arrow = "▲"
			color = COLOR_UPGRADE
		else:
			arrow = "▼"
			color = COLOR_DOWNGRADE

		var value_str: String
		if is_pct:
			value_str = "%s %+.0f%% %s" % [arrow, delta_val, stat_name]
		else:
			value_str = "%s %+.0f %s" % [arrow, delta_val, stat_name]

		var lbl := Label.new()
		lbl.text = value_str
		UIThemes.set_font_size(lbl, _text_size())
		lbl.add_theme_color_override("font_color", color)
		_comparison_container.add_child(lbl)


func _collect_stat_values(item: ItemData) -> Dictionary:
	## Returns {Enums.Stat -> {"flat": float, "pct": float}} for an item's stat_modifiers.
	var result: Dictionary = {}
	if not item:
		return result
	for mod_idx in range(item.stat_modifiers.size()):
		var mod: StatModifier = item.stat_modifiers[mod_idx]
		if not result.has(mod.stat):
			result[mod.stat] = {"flat": 0.0, "pct": 0.0}
		if mod.modifier_type == Enums.ModifierType.FLAT:
			result[mod.stat]["flat"] += mod.value
		else:
			result[mod.stat]["pct"] += mod.value
	return result
