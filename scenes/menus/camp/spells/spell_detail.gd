extends VBoxContainer
## The selected spell, on the right of the Spells page: what it does, and where
## its item and its gems are.

const _Pattern := preload("res://scenes/menus/camp/spells/spell_pattern.gd")
const _WIDTH := 430.0
const _TITLE_SIZE := 54
const _PATTERN_ROOM := Vector2(430, 300)


## `entry`: see spells_page.gd.
func show_entry(entry: Dictionary, character_id: String) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	add_theme_constant_override("separation", DesignTokens.GAP_S)
	custom_minimum_size.x = _WIDTH
	var recipe: SpellRecipe = entry["recipe"]
	_add_title(entry["title"], DesignTokens.hero_accent(character_id))
	if not entry["known"]:
		_add_text("A spell sleeps in this mix. Take the item (%s), link %s to it, and see." % [
			SpellBook.describe_item(recipe), _count(recipe.get_gem_count(), "gem")], 26)
		return
	_add_text(recipe.skill.description, 26, DesignTokens.FLAME_PALE)
	_add_text(_describe_cost(recipe.skill), 24)
	_add_gap()
	if entry["ready"]:
		_add_pattern(entry["assembly"], character_id)
		_add_text("Move one away and the spell goes to sleep.", 22, DesignTokens.BONE_DIM)
		_add_text("F  show it in the backpack", 24, DesignTokens.FLAME_SOFT)
	else:
		_add_ingredients(recipe, character_id)
		_add_text("Link the gems to the item again to wake it up.", 22, DesignTokens.BONE_DIM)


func _add_title(text: String, accent: Color) -> void:
	add_child(CampKit.fitted_title(text, Vector2(_WIDTH, 66), _TITLE_SIZE))
	var rule := CubeBrush.new()
	rule.step = 5.0
	rule.color = accent
	rule.custom_minimum_size = Vector2(_WIDTH - 20, 10)
	add_child(rule)
	rule.paint()


func _add_pattern(assembly: SpellBook.Assembly, character_id: String) -> void:
	var pattern := _Pattern.new()
	pattern.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pattern.setup(assembly, GameManager.party.grid_inventories[character_id], _PATTERN_ROOM)
	add_child(pattern)


## Each part of the recipe, and where the party has some.
func _add_ingredients(recipe: SpellRecipe, character_id: String) -> void:
	_add_ingredient(SpellBook.describe_item(recipe), recipe.accepts_item, character_id)
	for family in recipe.gems:
		var gem_name: String = SpellBook.get_example_gem(family).display_name
		_add_ingredient("%d × %s" % [recipe.gems[family], gem_name],
			func(item: ItemData) -> bool: return SpellBook.get_gem_family(item) == family, character_id)


func _add_ingredient(text: String, matches: Callable, character_id: String) -> void:
	_add_text(text, 28)
	_add_text(_locate(matches, character_id), 21, DesignTokens.BONE_DIM)


## "2 in this backpack, 1 in the stash", or that there is none.
func _locate(matches: Callable, character_id: String) -> String:
	var party: Party = GameManager.party
	var places: PackedStringArray = []
	for id in party.grid_inventories:
		var count: int = 0
		for placed in party.grid_inventories[id].get_all_placed_items():
			count += 1 if matches.call(placed.item_data) else 0
		if count > 0:
			places.append("%d in %s" % [count, "this backpack" if id == character_id
				else party.roster[id].display_name + "'s backpack"])
	var stored: int = party.get_store().filter(matches).size()
	if stored > 0:
		places.append("%d %s" % [stored, party.tell_store()])
	return ", ".join(places) if not places.is_empty() else "None left"


func _describe_cost(skill: SkillData) -> String:
	var cost: String = "Costs %d MP" % skill.mp_cost if skill.mp_cost > 0 else "Costs no MP"
	if skill.use_all_mp:
		cost = "Costs all the MP left"
	if skill.cooldown_turns > 0:
		cost += ", then %s to recharge" % _count(skill.cooldown_turns, "turn")
	return cost


func _count(number: int, noun: String) -> String:
	return "%d %s%s" % [number, noun, "" if number == 1 else "s"]


func _add_text(text: String, font_size: int, color: Color = DesignTokens.BONE) -> void:
	var label: Label = CampKit.label(text, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = _WIDTH
	add_child(label)


func _add_gap() -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = DesignTokens.GAP_L
	add_child(gap)
