extends PanelContainer
## Action selection menu for player turns: Attack, Defend, Skills, Flee.
## Defend/Flee show a Confirm/Cancel step; Attack/Skills/Items go directly to targeting.

signal action_chosen(action_type: int, skill: SkillData, target_type: int, item: ItemData)
signal category_selected(action_type: int)  ## Emitted when a top-level button is clicked (before sub-menu)
signal weapon_attack_chosen(weapon: ItemData)  ## Single weapon attack
signal category_hovered(action_type: int)  ## Mouse/focus entered an enabled top-level button
signal category_unhovered(action_type: int)  ## Mouse/focus left a top-level button
signal returned_to_root  ## Sub-menu closed, top-level buttons shown again
signal skill_hovered(skill: SkillData)  ## Mouse entered a skill button
signal weapon_hovered(weapon: ItemData)  ## Mouse entered a weapon button
signal submenu_unhovered  ## Mouse left a skill or weapon button

var _current_entity: CombatEntity
var _skill_buttons: Array = []
var _item_buttons: Array = []
var _weapon_buttons: Array = []

# Confirm flow state (only used by Defend action)
var _confirm_action: int = -1
var _confirm_skill: SkillData = null
var _confirm_target_type: int = -1

# Flee dialog
var _back_btn: Button = null

@onready var _main_buttons: VBoxContainer = $HBox/MainButtons
@onready var _attack_btn: Button = $HBox/MainButtons/AttackButton
@onready var _defend_btn: Button = $HBox/MainButtons/DefendButton
@onready var _skills_btn: Button = $HBox/MainButtons/SkillsButton
@onready var _items_btn: Button = $HBox/MainButtons/ItemsButton
@onready var _flee_btn: Button = $HBox/MainButtons/FleeButton
@onready var _skill_list_scroll: ScrollContainer = $HBox/SkillList
@onready var _skill_list: VBoxContainer = $HBox/SkillList/VBox
@onready var _item_list_scroll: ScrollContainer = $HBox/ItemList
@onready var _item_list: VBoxContainer = $HBox/ItemList/VBox
@onready var _skill_details: PanelContainer = $HBox/SkillDetails
@onready var _skill_details_name: Label = $HBox/SkillDetails/Scroll/Margin/VBox/NameLabel
@onready var _skill_details_desc: Label = $HBox/SkillDetails/Scroll/Margin/VBox/DescLabel
@onready var _item_details: PanelContainer = $HBox/ItemDetails
@onready var _item_details_name: Label = $HBox/ItemDetails/Scroll/Margin/VBox/NameLabel
@onready var _item_details_desc: Label = $HBox/ItemDetails/Scroll/Margin/VBox/DescLabel
@onready var _attack_details: PanelContainer = $HBox/AttackDetails
@onready var _attack_details_title: Label = $HBox/AttackDetails/Scroll/Margin/VBox/TitleLabel
@onready var _attack_details_stats: Label = $HBox/AttackDetails/Scroll/Margin/VBox/StatsLabel
@onready var _target_prompt: Label = $HBox/TargetPrompt
@onready var _confirm_bar: VBoxContainer = $HBox/ConfirmBar
@onready var _confirm_label: Label = $HBox/ConfirmBar/ConfirmLabel
@onready var _confirm_btn: Button = $HBox/ConfirmBar/ConfirmButtons/ConfirmButton
@onready var _cancel_btn: Button = $HBox/ConfirmBar/ConfirmButtons/CancelButton


func _ready() -> void:
	# Remove background
	var empty_style := StyleBoxEmpty.new()
	add_theme_stylebox_override("panel", empty_style)

	_attack_btn.pressed.connect(_on_attack)
	_defend_btn.pressed.connect(_on_defend)
	_skills_btn.pressed.connect(_on_skills_open)
	_items_btn.pressed.connect(_on_items_open)
	_flee_btn.pressed.connect(_on_flee)
	_confirm_btn.pressed.connect(_on_confirm)
	_connect_category_hover(_attack_btn, Enums.CombatAction.ATTACK)
	_connect_category_hover(_defend_btn, Enums.CombatAction.DEFEND)
	_connect_category_hover(_skills_btn, Enums.CombatAction.SKILL)
	_connect_category_hover(_items_btn, Enums.CombatAction.ITEM)
	_connect_category_hover(_flee_btn, Enums.CombatAction.FLEE)
	_cancel_btn.pressed.connect(_on_cancel)
	_skill_list_scroll.visible = false
	_item_list_scroll.visible = false
	_skill_details.visible = false
	_item_details.visible = false
	_attack_details.visible = true
	_attack_details.modulate = Color.TRANSPARENT
	_target_prompt.visible = false
	_confirm_bar.visible = false

	# Back button — first child of MainButtons so it's always on top
	_back_btn = Button.new()
	_back_btn.text = "Back"
	_back_btn.visible = false
	_back_btn.pressed.connect(_on_back)
	_main_buttons.add_child(_back_btn)
	_main_buttons.move_child(_back_btn, 0)

	# Cap all sub-panels to MainButtons height after layout completes
	_cap_panel_heights.call_deferred()


func _connect_category_hover(btn: Button, action_type: int) -> void:
	btn.mouse_entered.connect(_on_category_hover.bind(btn, action_type))
	btn.focus_entered.connect(_on_category_hover.bind(btn, action_type))
	btn.mouse_exited.connect(_on_category_unhover.bind(action_type))
	btn.focus_exited.connect(_on_category_unhover.bind(action_type))


func _on_category_hover(btn: Button, action_type: int) -> void:
	if btn.visible and not btn.disabled:
		category_hovered.emit(action_type)


func _on_category_unhover(action_type: int) -> void:
	category_unhovered.emit(action_type)


func _cap_panel_heights() -> void:
	var max_h: float = _main_buttons.size.y
	if max_h <= 0:
		return
	# SkillList and ItemList are ScrollContainers — set their height to match
	_skill_list_scroll.custom_minimum_size.y = max_h
	_item_list_scroll.custom_minimum_size.y = max_h
	# Detail panels: set the inner ScrollContainer height
	$HBox/SkillDetails/Scroll.custom_minimum_size.y = max_h
	$HBox/ItemDetails/Scroll.custom_minimum_size.y = max_h
	$HBox/AttackDetails/Scroll.custom_minimum_size.y = max_h


func show_for_entity(entity: CombatEntity, can_flee: bool = true) -> void:
	_current_entity = entity
	_attack_btn.disabled = false
	_defend_btn.disabled = false
	_skills_btn.disabled = false
	_items_btn.disabled = false
	_flee_btn.disabled = false
	_show_action_buttons(true)
	_hide_all_sub()
	_flee_btn.disabled = not can_flee

	# Disable skills button if no skills available
	var skills: Array = entity.get_available_skills()
	_skills_btn.disabled = skills.is_empty()

	# Check if entity has any usable combat items
	var has_combat_items: bool = false
	if entity.grid_inventory:
		var placed_items: Array = entity.grid_inventory.get_all_placed_items()
		for i in range(placed_items.size()):
			var placed: GridInventory.PlacedItem = placed_items[i]
			var item: ItemData = placed.item_data
			if item.item_type == Enums.ItemType.CONSUMABLE and item.use_skill:
				if item.use_skill.usage == Enums.SkillUsage.COMBAT or item.use_skill.usage == Enums.SkillUsage.BOTH:
					has_combat_items = true
					break
	_items_btn.disabled = not has_combat_items

	visible = true


func hide_menu() -> void:
	visible = false
	_hide_all_sub()
	_show_action_buttons(true)


func show_disabled() -> void:
	## Show menu with all buttons greyed out — used during enemy turns and animations.
	_hide_all_sub()
	_show_action_buttons(true)
	_attack_btn.disabled = true
	_defend_btn.disabled = true
	_skills_btn.disabled = true
	_items_btn.disabled = true
	_flee_btn.disabled = true
	visible = true


# === Main Actions ===

func _on_attack() -> void:
	category_selected.emit(Enums.CombatAction.ATTACK)

	var weapons: Array = _current_entity.get_equipped_weapons() if _current_entity else []

	# UX improvement: skip the weapon-list step when there's only one option.
	# Empty list also short-circuits to a null-weapon (bare-fist) attack so the
	# player never gets stuck staring at an empty submenu.
	if weapons.size() <= 1:
		var chosen: ItemData = weapons[0] if weapons.size() == 1 else null
		weapon_attack_chosen.emit(chosen)
		return

	# Multi-weapon: show the list
	_hide_all_sub()
	_show_action_buttons(false)
	_build_weapon_list(weapons)
	_skill_list_scroll.visible = true
	_back_btn.visible = true


func _on_defend() -> void:
	category_selected.emit(Enums.CombatAction.DEFEND)
	_hide_all_sub()
	_show_action_buttons(false)
	_show_inline_confirm("Defend this turn?", func() -> void:
		action_chosen.emit(Enums.CombatAction.DEFEND, null, Enums.TargetType.SELF, null)
	)


func _on_flee() -> void:
	category_selected.emit(Enums.CombatAction.FLEE)
	_hide_all_sub()
	_show_action_buttons(false)
	_show_inline_confirm("Attempt to flee?", func() -> void:
		action_chosen.emit(Enums.CombatAction.FLEE, null, Enums.TargetType.SELF, null)
	)


func _on_flee_confirmed() -> void:
	action_chosen.emit(Enums.CombatAction.FLEE, null, Enums.TargetType.SELF, null)


func _on_skills_open() -> void:
	category_selected.emit(Enums.CombatAction.SKILL)
	_hide_all_sub()
	_show_action_buttons(false)
	_skill_list_scroll.visible = true
	_back_btn.visible = true
	_build_skill_list()


func _on_items_open() -> void:
	category_selected.emit(Enums.CombatAction.ITEM)
	_hide_all_sub()
	_show_action_buttons(false)
	_item_list_scroll.visible = true
	_back_btn.visible = true
	_build_item_list()


func _hide_all_sub() -> void:
	_skill_list_scroll.visible = false
	_skill_details.visible = false
	_item_list_scroll.visible = false
	_item_details.visible = false
	_attack_details.modulate = Color.TRANSPARENT
	_target_prompt.visible = false
	_confirm_bar.visible = false
	_back_btn.visible = false
	_clear_inline_confirm()
	# Clear weapon buttons from skill list (shared container)
	for btn in _weapon_buttons:
		if is_instance_valid(btn):
			btn.queue_free()
	_weapon_buttons.clear()


func _show_action_buttons(show: bool) -> void:
	_attack_btn.visible = show
	_defend_btn.visible = show
	_skills_btn.visible = show
	_items_btn.visible = show
	_flee_btn.visible = show


func _on_back() -> void:
	_reset_all_button_pressed()
	_hide_all_sub()
	_clear_inline_confirm()
	_show_action_buttons(true)
	returned_to_root.emit()


func show_selection_info(selected_name: String) -> void:
	## Keeps the selected weapon/skill button in its pressed state.
	## Resets all others to default.
	_reset_all_button_pressed()
	for btn in _weapon_buttons:
		if btn is Button and btn.text == selected_name:
			btn.toggle_mode = true
			btn.set_pressed_no_signal(true)
	for btn in _skill_buttons:
		if btn is Button:
			# Match exact name or name followed by " (" for MP cost suffix
			if btn.text == selected_name or btn.text.begins_with(selected_name + " ("):
				btn.toggle_mode = true
				btn.set_pressed_no_signal(true)


func _reset_all_button_pressed() -> void:
	for btn in _weapon_buttons:
		if btn is Button:
			btn.toggle_mode = false
			btn.set_pressed_no_signal(false)
	for btn in _skill_buttons:
		if btn is Button:
			btn.toggle_mode = false
			btn.set_pressed_no_signal(false)


func go_back() -> void:
	## Called externally (e.g. right-click) to trigger the back action.
	## Only does something if we're in a sub-menu.
	if not _back_btn.visible:
		return
	_on_back()


var _inline_confirm_nodes: Array[Node] = []

func _show_inline_confirm(text: String, on_confirm: Callable) -> void:
	_clear_inline_confirm()
	var panel := PanelContainer.new()
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.1, 0.1, 0.12, 0.85)
	panel_style.corner_radius_top_left = 4
	panel_style.corner_radius_top_right = 4
	panel_style.corner_radius_bottom_left = 4
	panel_style.corner_radius_bottom_right = 4
	panel_style.content_margin_left = 8
	panel_style.content_margin_right = 8
	panel_style.content_margin_top = 6
	panel_style.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", panel_style)
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(label)
	_main_buttons.add_child(panel)
	_inline_confirm_nodes.append(panel)

	var confirm_btn := Button.new()
	confirm_btn.text = "Confirm"
	confirm_btn.pressed.connect(on_confirm)
	_main_buttons.add_child(confirm_btn)
	_inline_confirm_nodes.append(confirm_btn)

	_back_btn.visible = true


func _clear_inline_confirm() -> void:
	for node in _inline_confirm_nodes:
		if is_instance_valid(node):
			node.queue_free()
	_inline_confirm_nodes.clear()


func _on_skill_selected(skill: SkillData) -> void:
	# All skills go directly to target selection - hover shows affected targets
	action_chosen.emit(Enums.CombatAction.SKILL, skill, skill.target_type, null)


func _on_item_selected(item: ItemData, _placed: GridInventory.PlacedItem) -> void:
	var skill: SkillData = item.use_skill
	if not skill:
		return

	# Pass item to battle.gd for removal after successful use
	action_chosen.emit(Enums.CombatAction.ITEM, skill, skill.target_type, item)


# === Confirm/Cancel ===

func _show_confirm(text: String, action: int, skill: SkillData, target_type: int) -> void:
	_confirm_action = action
	_confirm_skill = skill
	_confirm_target_type = target_type
	_confirm_label.text = text
	_skill_list_scroll.visible = false
	_skill_details.visible = false
	_item_list_scroll.visible = false
	_item_details.visible = false
	_attack_details.modulate = Color.TRANSPARENT
	_target_prompt.visible = false
	_confirm_bar.visible = true


func _on_confirm() -> void:
	var action := _confirm_action
	var skill := _confirm_skill
	var target_type := _confirm_target_type
	_clear_confirm()
	_confirm_bar.visible = false
	action_chosen.emit(action, skill, target_type, null)


func _on_cancel() -> void:
	_clear_confirm()
	_on_back()


func _clear_confirm() -> void:
	_confirm_action = -1
	_confirm_skill = null
	_confirm_target_type = -1


# === Skill List ===

func _build_skill_list() -> void:
	# Clear old skill buttons
	for btn in _skill_buttons:
		if is_instance_valid(btn):
			btn.queue_free()
	_skill_buttons.clear()

	if not _current_entity:
		return

	var skills: Array = _current_entity.get_available_skills()
	for i in range(skills.size()):
		var skill: SkillData = skills[i]
		var btn: Button = Button.new()
		var can_use: bool = _current_entity.can_use_skill(skill)
		var mp_text: String = " (%d MP)" % skill.mp_cost if skill.mp_cost > 0 else ""
		btn.text = "%s%s" % [skill.display_name, mp_text]
		btn.disabled = not can_use
		btn.pressed.connect(_on_skill_selected.bind(skill))
		btn.mouse_entered.connect(_on_skill_hovered.bind(skill))
		btn.mouse_exited.connect(_on_skill_unhovered)
		_skill_list.add_child(btn)
		_skill_buttons.append(btn)


func _on_skill_hovered(skill: SkillData) -> void:
	skill_hovered.emit(skill)
	_skill_details_name.text = skill.display_name
	var desc_parts: Array = []
	if skill.has_damage():
		var scaling_parts: Array = []
		if skill.physical_scaling > 0.0:
			scaling_parts.append("Phys: %.1fx" % skill.physical_scaling)
		if skill.magical_scaling > 0.0:
			scaling_parts.append("Mag: %.1fx" % skill.magical_scaling)
		desc_parts.append("Scaling: %s" % " / ".join(scaling_parts))
	if skill.mp_cost > 0:
		desc_parts.append("MP: %d" % skill.mp_cost)
	if skill.cooldown_turns > 0:
		desc_parts.append("Cooldown: %d turns" % skill.cooldown_turns)
	desc_parts.append(skill.description)
	_skill_details_desc.text = "\n".join(desc_parts)
	_skill_details.visible = true


func _on_skill_unhovered() -> void:
	_skill_details.visible = false
	submenu_unhovered.emit()


# === Item List ===

func _build_item_list() -> void:
	# Clear old item buttons
	for btn in _item_buttons:
		if is_instance_valid(btn):
			btn.queue_free()
	_item_buttons.clear()

	if not _current_entity:
		return

	# Get grid inventory for this character
	var inv: GridInventory = _current_entity.grid_inventory
	if not inv:
		return

	# Get all placed consumables that can be used in combat
	var placed_items: Array = inv.get_all_placed_items()
	for i in range(placed_items.size()):
		var placed: GridInventory.PlacedItem = placed_items[i]
		var item: ItemData = placed.item_data

		# Filter: must be consumable with use_skill that's usable in combat
		if item.item_type != Enums.ItemType.CONSUMABLE:
			continue
		if not item.use_skill:
			continue
		if item.use_skill.usage != Enums.SkillUsage.COMBAT and item.use_skill.usage != Enums.SkillUsage.BOTH:
			continue

		var btn: Button = Button.new()
		btn.text = item.display_name
		btn.pressed.connect(_on_item_selected.bind(item, placed))
		btn.mouse_entered.connect(_on_item_hovered.bind(item))
		btn.mouse_exited.connect(_on_item_unhovered)
		_item_list.add_child(btn)
		_item_buttons.append(btn)


func _on_item_hovered(item: ItemData) -> void:
	_item_details_name.text = item.display_name
	var desc_parts: Array = []
	if item.use_skill:
		if item.use_skill.heal_amount > 0:
			desc_parts.append("Heals: %d HP" % item.use_skill.heal_amount)
		if item.use_skill.has_damage():
			var scaling_parts: Array = []
			if item.use_skill.physical_scaling > 0.0:
				scaling_parts.append("Phys: %.1fx" % item.use_skill.physical_scaling)
			if item.use_skill.magical_scaling > 0.0:
				scaling_parts.append("Mag: %.1fx" % item.use_skill.magical_scaling)
			desc_parts.append("Scaling: %s" % " / ".join(scaling_parts))
	desc_parts.append(item.description)
	_item_details_desc.text = "\n".join(desc_parts)
	_item_details.visible = true


func _on_item_unhovered() -> void:
	_item_details.visible = false


# === Attack Details ===

func _build_attack_details() -> void:
	if not _current_entity:
		return

	var lines: Array = []

	# Physical & Magical power
	var phys_power: int = _current_entity.get_total_weapon_physical_power()
	var mag_power: int = _current_entity.get_total_weapon_magical_power()
	var phys_atk: float = _current_entity.get_effective_stat(Enums.Stat.PHYSICAL_ATTACK)
	var mag_atk: float = _current_entity.get_effective_stat(Enums.Stat.MAGICAL_ATTACK)
	lines.append("Phys: %d power + %.0f ATK" % [phys_power, phys_atk])
	lines.append("Mag: %d power + %.0f ATK" % [mag_power, mag_atk])

	# Crit info
	var luck: float = _current_entity.get_effective_stat(Enums.Stat.LUCK)
	var crit_rate: float = Constants.BASE_CRITICAL_RATE + luck * Constants.LUCK_CRIT_SCALING
	var bonus_crit: float = _current_entity.get_effective_stat(Enums.Stat.CRITICAL_RATE) / 100.0
	crit_rate = clampf(crit_rate + bonus_crit, 0.0, Constants.MAX_CRITICAL_RATE)
	lines.append("Crit: %.0f%%" % (crit_rate * 100.0))

	# Gem effects from tool modifier states
	var effects: Array = []
	var tool_keys: Array = _current_entity.tool_modifier_states.keys()
	for i in range(tool_keys.size()):
		var state: ToolModifierState = _current_entity.tool_modifier_states[tool_keys[i]]
		if state.force_aoe:
			effects.append("AoE (hits all enemies)")
		for proc in state.status_procs:
			var effect_name: String = Enums.get_status_effect_name(proc.type)
			effects.append("%s (%.0f%%)" % [effect_name, proc.chance * 100.0])
		for j in range(state.active_modifiers.size()):
			var mod_info: Dictionary = state.active_modifiers[j]
			var rule: ConditionalModifierRule = mod_info.rule
			for k in range(rule.stat_bonuses.size()):
				var stat_mod: StatModifier = rule.stat_bonuses[k]
				effects.append(stat_mod.get_description())

	if not effects.is_empty():
		lines.append("")
		lines.append("Gem Effects:")
		for effect in effects:
			lines.append("  %s" % effect)

	_attack_details_title.text = "Attack"
	_attack_details_stats.text = "\n".join(lines)


# === Weapon List (for multi-weapon characters) ===

const _MULTI_STRIKE_NAMES: Array[String] = ["", "", "Dual Strike", "Triple Strike", "Quadruple Strike"]

func _build_weapon_list(weapons: Array) -> void:
	# Clear everything from the shared skill list container
	for child in _skill_list.get_children():
		child.queue_free()
	_skill_buttons.clear()
	_weapon_buttons.clear()

	# Individual weapon buttons
	for i in range(weapons.size()):
		var weapon: ItemData = weapons[i]
		var btn := Button.new()
		btn.text = weapon.display_name
		btn.pressed.connect(_on_weapon_selected.bind(weapon))
		btn.mouse_entered.connect(func() -> void: weapon_hovered.emit(weapon))
		btn.mouse_exited.connect(func() -> void: submenu_unhovered.emit())
		_skill_list.add_child(btn)
		_weapon_buttons.append(btn)


func _on_weapon_selected(weapon: ItemData) -> void:
	weapon_attack_chosen.emit(weapon)
