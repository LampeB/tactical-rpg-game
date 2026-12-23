extends VBoxContainer
## The chosen passive, on the right of the map: what it gives, and what the hero
## learns on the way to it.

const _WIDTH := 390.0
const _TITLE_SIZE := 54
## Steps named one by one; the others are counted.
const _MAX_STEPS := 6


## `route`: passives to learn, the last one being `node`; empty when it is known
## or out of reach.
func show_passive(node: PassiveNodeData, route: Array[PassiveNodeData], known: bool, accent: Color) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	add_theme_constant_override("separation", DesignTokens.GAP_S)
	add_child(CampKit.fitted_title(node.display_name, Vector2(_WIDTH, 66), _TITLE_SIZE))
	var rule := CubeBrush.new()
	rule.step = 5.0
	rule.color = accent
	rule.custom_minimum_size = Vector2(_WIDTH - 20, 10)
	add_child(rule)
	rule.paint()
	for line in describe(node):
		_add_text(line, 30)
	_add_text(node.description, 24, DesignTokens.FLAME_PALE)
	if known:
		_add_text("Learnt.", 26, DesignTokens.GAIN)
	elif route.is_empty():
		_add_text("No way leads there yet.", 26, DesignTokens.BONE_DIM)
	elif route.size() > 1:
		_add_steps(route)


## What the passive gives, one line for each bonus.
static func describe(node: PassiveNodeData) -> PackedStringArray:
	var lines: PackedStringArray = []
	for modifier in node.stat_modifiers:
		var is_share: bool = modifier.modifier_type == Enums.ModifierType.PERCENT \
			or modifier.stat in [Enums.Stat.CRITICAL_RATE, Enums.Stat.CRITICAL_DAMAGE]
		lines.append("%+d%s %s" % [int(modifier.value), "%" if is_share else "",
			Enums.get_stat_name(modifier.stat)])
	if not node.special_effect_id.is_empty():
		lines.append(PassiveEffects.get_description(node.special_effect_id))
	return lines


func _add_steps(route: Array[PassiveNodeData]) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = DesignTokens.GAP_L
	add_child(gap)
	_add_text("On the way", 26, DesignTokens.BONE_DIM)
	var steps: Array[PassiveNodeData] = route.slice(0, -1)
	for step in steps.slice(0, _MAX_STEPS):
		_add_text("%s: %s" % [step.display_name, ", ".join(describe(step))], 23)
	if steps.size() > _MAX_STEPS:
		_add_text("and %d more" % (steps.size() - _MAX_STEPS), 23, DesignTokens.BONE_DIM)


func _add_text(text: String, font_size: int, color: Color = DesignTokens.BONE) -> void:
	if text.is_empty():
		return
	var label: Label = CampKit.label(text, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = _WIDTH
	add_child(label)
