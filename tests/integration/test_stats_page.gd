extends GutTest
## All stats page of the game menu (scenes/menus/camp/stats_page.gd) and its numbers
## (HeroSheet).

const Menu = preload("res://scenes/menus/game_menu.gd")
const _HERO := "warrior"
const _NAMES: Array[String] = ["Physical attack", "Weapon power", "Magical attack", "Magic power",
	"Critical chance", "Critical damage", "Health", "Physical defense", "Magical defense", "Armor",
	"Spirit shield", "Mana", "Speed", "Luck", "Effects"]

var _menu: CanvasLayer
var _page: Control


func before_each() -> void:
	_close_tutorials()
	GameManager.new_game()
	_menu = load("res://scenes/menus/game_menu.tscn").instantiate()
	add_child_autofree(_menu)
	_menu.open_tab(Menu.Tab.STATS)
	_page = _menu._views[Menu.Tab.STATS]


func after_each() -> void:
	_menu._close()
	_close_tutorials()
	get_tree().paused = false


func test_every_number_of_the_hero_has_a_row() -> void:
	assert_eq(_page._rows.size(), _NAMES.size())
	for i in range(_NAMES.size()):
		assert_eq(_page._lines[i].name, _NAMES[i])
		assert_false(_page._lines[i].about.is_empty())


func test_the_sources_add_up() -> void:
	for id in GameManager.party.squad:
		for line in HeroSheet.make(id):
			if line.name in ["Effects", "Critical chance"]:
				continue
			var total: float = 0.0
			for source in line.sources:
				assert_false(source[1].contains(" of "), "no share of a total at the start")
				total += source[1].to_float()
			assert_eq(int(total), int(line.value), "%s of %s" % [line.name, id])


func test_the_critical_chance_counts_luck_like_a_fight() -> void:
	var entity: CombatEntity = HeroStats.entity_of(_HERO)
	var luck: float = entity.get_effective_stat(Enums.Stat.LUCK)
	assert_gt(luck, 0.0)
	assert_almost_eq(HeroStats.critical_chance(entity),
		100.0 * (Constants.BASE_CRITICAL_RATE + luck * Constants.LUCK_CRIT_SCALING)
		+ entity.get_effective_stat(Enums.Stat.CRITICAL_RATE), 0.001)
	assert_true(_names_of(_line(_HERO, "Critical chance")).has("Luck"))


func test_the_critical_chance_has_a_ceiling() -> void:
	var entity: CombatEntity = HeroStats.entity_of(_HERO)
	entity.character_data = entity.character_data.duplicate()
	entity.character_data.luck = 100000
	assert_almost_eq(HeroStats.critical_chance(entity), Constants.MAX_CRITICAL_RATE * 100.0, 0.001)


func test_a_passive_is_named_where_it_counts() -> void:
	var node: PassiveNodeData = _find_passive(func(n: PassiveNodeData) -> bool:
		return not n.stat_modifiers.is_empty() and n.stat_modifiers[0].stat == Enums.Stat.MAX_HP)
	GameManager.party.unlock_passive(_HERO, node.id)
	assert_true(_names_of(_line(_HERO, "Health")).has(node.display_name))


func test_a_passive_effect_is_told() -> void:
	var node: PassiveNodeData = _find_passive(func(n: PassiveNodeData) -> bool:
		return not PassiveEffects.get_description(n.special_effect_id).is_empty())
	assert_eq(_line(_HERO, "Effects").value, "None")
	GameManager.party.unlock_passive(_HERO, node.id)
	var line: HeroSheet.Line = _line(_HERO, "Effects")
	assert_eq(line.value, "1")
	assert_string_starts_with(line.sources[0][0], node.display_name)


func test_an_item_effect_is_told() -> void:
	_wear([["ember_heart_pendant", Vector2i(0, 0)]])
	assert_eq(_effects(), ["Ember Heart Pendant: " + PassiveEffects.get_description("thorns")])


func test_only_the_first_weapon_tells_its_chances_and_its_cost() -> void:
	_wear([["sword_common", Vector2i(0, 0)], ["megummy_gem_common", Vector2i(1, 0)],
		["dagger_common", Vector2i(0, 5)], ["poison_gem_common", Vector2i(1, 5)]])
	var told: String = "\n".join(_effects())
	assert_string_contains(told, "deals 10 damage to the hero per attack")
	assert_false(told.contains("Poisoned"), "a fight reads the first weapon only")


func test_the_best_healing_weapon_alone_is_told() -> void:
	_wear([["sword_common", Vector2i(0, 0)], ["dagger_common", Vector2i(4, 0)]])
	var weapons: Array = GameManager.party.grid_inventories[_HERO].get_all_placed_items()
	var healing: Array[float] = [0.1, 0.2]
	for i in range(weapons.size()):
		weapons[i].item_data = weapons[i].item_data.duplicate()
		weapons[i].item_data.innate_lifesteal_percent = healing[i]
		weapons[i].item_data.extra_hit_count = i + 1
		weapons[i].item_data.extra_hit_damage_fraction = 0.5
		weapons[i].item_data.innate_force_aoe = true
	_learn("lifesteal_5")
	assert_eq(_effects(), ["Sword, Dagger: hits every enemy", "Dagger: heals 20% of the damage dealt",
		"Dagger: 2 more hits at 50% damage"])


func test_an_effect_given_twice_counts_once() -> void:
	_wear([["ember_heart_pendant", Vector2i(0, 0)]])
	_learn("thorns")
	_learn("start_shield")
	var line: HeroSheet.Line = _line(_HERO, "Effects")
	assert_eq(line.value, "2")
	assert_string_starts_with(line.sources[0][0], "Ember Heart Pendant, ")
	assert_eq(line.sources[1][0].count(","), 1, "the two passives with a shield, named together")


func test_a_passive_share_counts_on_the_whole() -> void:
	var sheet := HeroSheet.new()
	var line := HeroSheet.Line.new()
	var bonus := StatModifier.new()
	bonus.stat = Enums.Stat.SPEED
	bonus.modifier_type = Enums.ModifierType.PERCENT
	bonus.value = 15.0
	var node := PassiveNodeData.new()
	node.display_name = "Swift"
	node.stat_modifiers = [bonus]
	sheet._passives = [node]
	sheet._add_modifiers(line, Enums.Stat.SPEED, "")
	assert_eq(line.sources[0], PackedStringArray(["Swift", "+15% of all"]))


func test_a_linked_gem_is_named_with_its_item() -> void:
	_wear([["sword_common", Vector2i(0, 0)], ["megummy_gem_common", Vector2i(1, 0)]])
	assert_true(_names_of(_line(_HERO, "Physical attack")).has("MeGummy, on Sword"))


func test_a_defense_stops_at_a_hundred() -> void:
	var hero: CharacterData = GameManager.party.roster[_HERO]
	var before: int = hero.physical_defense
	hero.physical_defense = 250
	assert_eq(_line(_HERO, "Physical defense").value, "100%")
	assert_eq(_menu._plate._value_of(HeroStats.entity_of(_HERO), Enums.Stat.PHYSICAL_DEFENSE), 100)
	hero.physical_defense = before


func test_no_line_for_an_unknown_hero() -> void:
	assert_eq(HeroSheet.make("nobody").size(), 0)


func test_the_mouse_chooses_a_number() -> void:
	_page._rows[6].mouse_entered.emit()
	assert_eq(_page._selected, 6)
	assert_eq(_page._detail.get_child(0).get_child(0).text, _page._lines[6].value, "the number, in large")
	assert_eq(_page._detail.get_child(1).text, "Health")


func test_up_and_down_go_round_the_numbers() -> void:
	_press(KEY_UP)
	assert_eq(_page._selected, _NAMES.size() - 1)
	_press(KEY_DOWN)
	assert_eq(_page._selected, 0)


func test_the_same_number_stays_chosen_from_one_hero_to_the_next() -> void:
	_page._select(6)
	var before: String = _page._lines[6].value
	_press_menu(KEY_E)
	assert_eq(_page._selected, 6)
	assert_ne(_page._lines[6].value, before)


func _line(id: String, title: String) -> HeroSheet.Line:
	return HeroSheet.make(id)[_NAMES.find(title)]


func _effects() -> Array:
	return _names_of(_line(_HERO, "Effects"))


## Puts these in an empty backpack of the hero: [item id, cell].
func _wear(items: Array) -> void:
	var template := GridTemplate.new()
	template.width = 10
	template.height = 10
	var inventory := GridInventory.new(template)
	GameManager.party.grid_inventories[_HERO] = inventory
	for entry in items:
		assert_not_null(inventory.place_item(ItemDatabase.get_item(entry[0]), entry[1], 0), entry[0])


func _names_of(line: HeroSheet.Line) -> Array:
	return line.sources.map(func(source: PackedStringArray) -> String: return source[0])


## Every passive of the tree with this effect.
func _learn(effect_id: String) -> void:
	for node in PassiveTreeDatabase.get_passive_tree().nodes:
		if node.special_effect_id == effect_id:
			GameManager.party.unlock_passive(_HERO, node.id)


func _find_passive(accepts: Callable) -> PassiveNodeData:
	for node in PassiveTreeDatabase.get_passive_tree().nodes:
		if accepts.call(node):
			return node
	return null


func _press_menu(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	_menu._input(event)


func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	_page._input(event)


func _close_tutorials() -> void:
	while TutorialManager.is_showing():
		TutorialManager._dismiss()
