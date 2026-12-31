extends VBoxContainer
## The smith's workbench (docs/crafting-system.md): known recipes, what the
## selected one melts and gives, and the action that forges it. The best items
## are chosen on their own; a click on an ingredient tries the next one.

signal recipe_selected(result: ItemData)
## The cursor is on an ingredient; `pick` is null when the party has none.
signal slot_pointed(ingredient: CraftingIngredient, pick: CraftingSystem.Pick)
signal slot_left()
signal forge_requested()

const _Slot := preload("res://scenes/crafting/forge_slot.gd")
const _RECIPE_SIZE := 24
const _TILE := 84.0
const _TEXT_SIZE := 20
const _READY := "ready"

var recipe: CraftingRecipeData = null
var picks: Array[CraftingSystem.Pick] = []

var _recipes: Array[CraftingRecipeData] = []
var _character_id: String = ""
var _wanted: Dictionary = {}  ## slot -> Pick chosen by the player
var _rows: Array[BrushButton] = []
var _states: Array[Label] = []  ## _READY or how many are missing, on each row
var _ingredients: Array[CraftingIngredient] = []  ## one per slot
var _slots: Array[Control] = []
var _result: Control = null
var _list := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _tiles: HBoxContainer = UiKit.hbox(DesignTokens.GAP_S)
var _story: Label = CampKit.label("", _TEXT_SIZE)
var _action := BrushAction.new()


func _init() -> void:
	add_theme_constant_override("separation", DesignTokens.GAP_M)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 0)
	_scroll.add_child(_list)
	add_child(_scroll)
	add_child(_tiles)
	_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story.custom_minimum_size.y = 58.0
	add_child(_story)
	_action.pressed.connect(forge_requested.emit)
	add_child(_action)


## Lists the recipes the party knows, with the same one selected when it can be.
func show_recipes(station: CraftingStationData, character_id: String) -> void:
	_character_id = character_id
	_recipes.clear()
	for known in station.recipes:
		if CraftingSystem.is_recipe_unlocked(known, GameManager.story_flags):
			_recipes.append(known)
	for row in _rows:
		_list.remove_child(row)
		row.queue_free()
	_rows.clear()
	_states.clear()
	for i in range(_recipes.size()):
		_add_row(i)
	if recipe in _recipes:
		_show_selected()
	elif not _recipes.is_empty():
		select(_find_first_ready())


func _add_row(index: int) -> void:
	var known: CraftingRecipeData = _recipes[index]
	var missing: int = CraftingSystem.pick_ingredients(known, GameManager.party).count(null)
	var row := BrushButton.new(known.display_name, _RECIPE_SIZE)
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_theme_font_override("font", CampKit.TITLE)
	if missing == 0:
		row.add_theme_color_override("font_color", DesignTokens.BONE)
	row.pressed.connect(select.bind(index))
	var state: Label = CampKit.label(_READY if missing == 0 else "%d missing" % missing, 20)
	state.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	state.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	state.grow_vertical = Control.GROW_DIRECTION_BOTH
	state.offset_right = -14.0
	row.add_child(state)
	_states.append(state)
	_list.add_child(row)
	_rows.append(row)


func _find_first_ready() -> int:
	for i in range(_recipes.size()):
		if CraftingSystem.can_craft(_recipes[i], GameManager.party):
			return i
	return 0


func select(index: int) -> void:
	if recipe != _recipes[index]:
		_wanted.clear()
	recipe = _recipes[index]
	_show_selected()
	_scroll_to_selected.call_deferred()
	recipe_selected.emit(get_result())


## Once the rows have their place.
func _scroll_to_selected() -> void:
	var index: int = _recipes.find(recipe)
	if index >= 0:
		_scroll.ensure_control_visible(_rows[index])


## The recipe before (-1) or after (1) the selected one.
func move_selection(step: int) -> void:
	if not _recipes.is_empty():
		select(posmod(_recipes.find(recipe) + step, _recipes.size()))
		AudioManager.play_sfx("button_click")


func get_result() -> ItemData:
	return ItemDatabase.get_item(recipe.result_item_id) if recipe else null


func can_forge() -> bool:
	return recipe != null and not null in picks


# ---------------------------------------------------------------------------
# Ingredients
# ---------------------------------------------------------------------------

func _show_selected() -> void:
	for i in range(_rows.size()):
		_rows[i].light(_recipes[i] == recipe)
		var color: Color = DesignTokens.BONE_DIM
		if _recipes[i] == recipe:
			color = DesignTokens.on_brush(_rows[i].brush.color)
		elif _states[i].text == _READY:
			color = DesignTokens.act_pale
		_states[i].add_theme_color_override("font_color", color)
	picks = CraftingSystem.pick_ingredients(recipe, GameManager.party, _character_id, _wanted)
	_ingredients = CraftingSystem.list_slots(recipe)
	if _result == null or _slots.size() != _ingredients.size():
		_make_slots()
	for i in range(_slots.size()):
		var pick: CraftingSystem.Pick = picks[i]
		_slots[i].setup(pick.item if pick else _find_sample(_ingredients[i]), pick != null, _TILE)
	_result.setup(get_result(), can_forge(), _TILE)
	_story.text = _tell_picks(_ingredients)
	_action.offer("Forge it", can_forge())


## The slots stay when the items in them change: a new one under a still cursor
## would tell of the wrong item until the row has placed it.
func _make_slots() -> void:
	for child in _tiles.get_children():
		_tiles.remove_child(child)
		child.queue_free()
	_slots.clear()
	for i in range(_ingredients.size()):
		if i > 0:
			_tiles.add_child(_make_sign("+"))
		_add_slot(i)
	_tiles.add_child(_make_sign("="))
	_result = _Slot.new()
	_result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tiles.add_child(_result)


func _make_sign(text: String) -> Label:
	var mark: Label = CampKit.label(text, 34, DesignTokens.BONE_DIM)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return mark


func _add_slot(index: int) -> void:
	var slot: Control = _Slot.new()
	slot.mouse_entered.connect(_point.bind(index))
	slot.mouse_exited.connect(slot_left.emit)
	slot.clicked.connect(_try_next.bind(index))
	_tiles.add_child(slot)
	_slots.append(slot)


func _point(index: int) -> void:
	slot_pointed.emit(_ingredients[index], picks[index])


## What the recipe takes from where, or what is missing.
func _tell_picks(ingredients: Array[CraftingIngredient]) -> String:
	var missing: Array[String] = []
	var taken: Array[String] = []
	for i in range(ingredients.size()):
		if picks[i] == null:
			missing.append(describe_ingredient(ingredients[i]))
		else:
			taken.append("%s (%s)" % [picks[i].item.display_name, _tell_place(picks[i])])
	if missing.is_empty():
		return "Melts " + ", ".join(taken)
	return "Missing: " + ", ".join(missing)


func _tell_place(pick: CraftingSystem.Pick) -> String:
	if pick.placed == null:
		return GameManager.party.tell_store()
	var hero: CharacterData = GameManager.party.roster.get(pick.character_id)
	return "worn by %s" % (hero.display_name if hero else pick.character_id)


static func describe_ingredient(ingredient: CraftingIngredient) -> String:
	var words: String = ingredient.item_family.replace("_", " ")
	if ingredient.min_rarity == Enums.Rarity.COMMON:
		return words
	return "%s (%s or better)" % [words, Constants.RARITY_NAMES[ingredient.min_rarity]]


## An item of the kind asked, for the picture of an empty slot.
func _find_sample(ingredient: CraftingIngredient) -> ItemData:
	var sample: ItemData = null
	for item in ItemDatabase.get_all_items():
		if CraftingSystem.item_matches(item, ingredient) \
				and (sample == null or item.rarity < sample.rarity):
			sample = item
	return sample


## Puts the next item that fits in this slot.
func _try_next(index: int) -> void:
	var free: Array[CraftingSystem.Pick] = CraftingSystem.list_free(_ingredients[index],
		GameManager.party, _character_id, _list_others(index))
	if free.size() < 2:
		return
	var current: int = 0
	for i in range(free.size()):
		if free[i].is_same_as(picks[index]):
			current = i
	_want(index, free[(current + 1) % free.size()])
	AudioManager.play_sfx("item_place")
	_point(index)


## Keeps the other slots as they are.
func _want(index: int, pick: CraftingSystem.Pick) -> void:
	for i in range(picks.size()):
		_wanted[i] = picks[i]
	_wanted[index] = pick
	for i in range(picks.size()):
		if _wanted[i] == null:
			_wanted.erase(i)
	_show_selected()


## The slot at this point of the screen that takes `item`, or -1.
func find_slot_for(item: ItemData, at: Vector2) -> int:
	for i in range(_slots.size()):
		if _slots[i].get_global_rect().has_point(at) \
				and CraftingSystem.item_matches(item, _ingredients[i]):
			return i
	return -1


## Lights the slots that take the item in hand; null puts them out.
func light_slots_for(item: ItemData) -> void:
	for i in range(_slots.size()):
		_slots[i].light(item != null and CraftingSystem.item_matches(item, _ingredients[i]))


## The player's choice for a slot: this item, where it is now.
func choose(index: int, item: ItemData, placed: GridInventory.PlacedItem) -> void:
	for pick in CraftingSystem.list_picks(_ingredients[index], GameManager.party, _character_id):
		if is_same(pick.item, item) and pick.placed == placed:
			_swap_out(index, pick)
			_want(index, pick)
			return


## The same item cannot be in two slots: they swap, unless there is another copy.
func _swap_out(index: int, pick: CraftingSystem.Pick) -> void:
	var free: Array[CraftingSystem.Pick] = CraftingSystem.list_free(_ingredients[index],
		GameManager.party, _character_id, _list_others(index))
	if free.any(pick.is_same_as):
		return
	for i in range(picks.size()):
		if i != index and pick.is_same_as(picks[i]):
			picks[i] = picks[index]


## What the other slots use.
func _list_others(index: int) -> Array[CraftingSystem.Pick]:
	var others: Array[CraftingSystem.Pick] = []
	for i in range(picks.size()):
		if i != index and picks[i]:
			others.append(picks[i])
	return others
