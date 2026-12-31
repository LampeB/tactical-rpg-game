extends Control
## Spells page of the game menu (docs/spell-recipes.md): the spells ready in the
## hero's backpack, the known ones taken apart, and those still to find.
##
## An entry of the list is a Dictionary: recipe, title, cost, known, ready, new,
## tiles (Array of {item, in_place}) and assembly when it is ready.

## The player wants to see this item of the backpack.
signal item_requested(item: GridInventory.PlacedItem)

const _Row := preload("res://scenes/menus/camp/spells/spell_row.gd")
const _Detail := preload("res://scenes/menus/camp/spells/spell_detail.gd")
const _LIST_WIDTH := 690.0
const _DETAIL_AT := 830.0
const _ROW_GAP := 8
const _UNKNOWN_TITLE := "???"

var _character_id: String = ""
var _entries: Array[Dictionary] = []
var _rows: Array[Control] = []
var _selected: int = -1
var _scroll := ScrollContainer.new()
var _list: VBoxContainer = UiKit.vbox(_ROW_GAP)
var _detail: VBoxContainer = _Detail.new()
var _summary: Label = CampKit.label("", 22, DesignTokens.FLAME_PALE)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_scroll.offset_right = _LIST_WIDTH + CampKit.CURVE
	add_child(_scroll)
	_scroll.add_child(_list)
	_detail.position = Vector2(_DETAIL_AT, 0)
	add_child(_detail)
	_summary.position = Vector2(205, -52)
	add_child(_summary)


func setup_embedded(character_id: String) -> void:
	_character_id = character_id
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_entries.clear()
	_rows.clear()
	_selected = -1
	_scroll.scroll_vertical = 0
	var inventory: GridInventory = GameManager.party.grid_inventories.get(character_id)
	if inventory == null:
		return
	_list_spells(inventory)
	GameManager.party.unseen_recipes.erase(character_id)
	_select(0)


func _list_spells(inventory: GridInventory) -> void:
	var assembled: Array[SpellBook.Assembly] = SpellBook.get_assembled(inventory)
	var ready_spells: Array[SpellBook.Assembly] = SpellBook.keep_strongest(assembled)
	_add_heading("Ready")
	for assembly in ready_spells:
		_add_entry(_describe(assembly.recipe, inventory, assembly))
	if ready_spells.is_empty():
		_list.add_child(CampKit.label("Link gems to a weapon or a shield to wake a spell.", 22,
			DesignTokens.BONE_DIM))
	var in_place: Array = assembled.map(func(a: SpellBook.Assembly) -> SpellRecipe: return a.recipe)
	var apart: Array[SpellRecipe] = []
	var unknown: Array[SpellRecipe] = []
	for recipe in SpellBook.get_recipes():
		if not GameManager.party.knows_recipe(_character_id, recipe):
			unknown.append(recipe)
		elif not recipe in in_place:
			apart.append(recipe)
	if not apart.is_empty():
		_add_heading("Known, taken apart")
	for recipe in apart:
		_add_entry(_describe(recipe, inventory))
	_list_unknown(unknown, inventory)
	_summary.text = "%d ready, %d known of %d" % [ready_spells.size(),
		SpellBook.get_recipes().size() - unknown.size(), SpellBook.get_recipes().size()]


## The next step of each line only: the ones after it are counted.
func _list_unknown(unknown: Array[SpellRecipe], inventory: GridInventory) -> void:
	if unknown.is_empty():
		return
	_add_heading("Not found yet")
	var shown_lines: Array[String] = []
	for recipe in unknown:
		if not recipe.line in shown_lines:
			shown_lines.append(recipe.line)
			_add_entry(_describe(recipe, inventory))
	var hidden: int = unknown.size() - shown_lines.size()
	if hidden > 0:
		_list.add_child(CampKit.label("and %d stronger" % hidden, 22, DesignTokens.BONE_DIM))


func _describe(recipe: SpellRecipe, inventory: GridInventory, assembly: SpellBook.Assembly = null) -> Dictionary:
	var known: bool = GameManager.party.knows_recipe(_character_id, recipe)
	var skill: SkillData = recipe.skill
	var cost: String = "%d MP" % skill.mp_cost if skill.mp_cost > 0 else "free"
	return {
		"recipe": recipe,
		"title": skill.display_name if known else _UNKNOWN_TITLE,
		"cost": "" if not known else "all MP" if skill.use_all_mp else cost,
		"known": known,
		"ready": assembly != null,
		"assembly": assembly,
		"new": skill.id in GameManager.party.unseen_recipes.get(_character_id, []),
		"tiles": _make_tiles(recipe, inventory, known),
	}


## The item, then its gems; those of a recipe still to find are not named.
func _make_tiles(recipe: SpellRecipe, inventory: GridInventory, known: bool) -> Array[Dictionary]:
	var progress: Dictionary = SpellBook.get_progress(inventory, recipe)
	var placed: GridInventory.PlacedItem = progress["item"]
	var parts: Array[ItemData] = SpellBook.get_ingredients(recipe)
	var tiles: Array[Dictionary] = [{
		"item": placed.item_data if placed else parts[0], "in_place": placed != null}]
	var left: Dictionary = progress["linked"].duplicate()
	for i in range(1, parts.size()):
		var family: String = SpellBook.get_gem_family(parts[i])
		var linked: bool = known and left.get(family, 0) > 0
		if linked:
			left[family] -= 1
		tiles.append({"item": parts[i] if known else null, "in_place": linked})
	return tiles


func _add_heading(text: String) -> void:
	_list.add_child(CampKit.list_heading(text, _Row.NAMES_END))


func _add_entry(entry: Dictionary) -> void:
	var row: Control = _Row.new()
	row.setup(entry, DesignTokens.hero_accent(_character_id))
	_list.add_child(row)
	row.pointed.connect(_select.bind(_entries.size()))
	_entries.append(entry)
	_rows.append(row)


func _select(index: int) -> void:
	if index == _selected or index >= _rows.size():
		return
	if _selected >= 0:
		_rows[_selected].select(false)
		AudioManager.play_sfx("button_click")
	_selected = index
	_rows[index].select(true)
	_detail.show_entry(_entries[index], _character_id)


func _move_selection(step: int) -> void:
	if _rows.is_empty():
		return
	_select(posmod(_selected + step, _rows.size()))
	if _selected == 0:
		_scroll.scroll_vertical = 0  # with the heading over it
	elif _selected == _rows.size() - 1:
		_scroll.scroll_vertical = int(_list.size.y)  # with the note under it
	else:
		_scroll.ensure_control_visible(_rows[_selected])


func _show_in_backpack() -> void:
	if _selected >= 0 and _entries[_selected]["ready"]:
		item_requested.emit(_entries[_selected]["assembly"].item)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_pressed() or TutorialManager.is_showing():
		return
	if event.is_action("move_down") or event.is_action("ui_down"):
		_move_selection(1)
	elif event.is_action("move_up") or event.is_action("ui_up"):
		_move_selection(-1)
	elif event is InputEventKey and event.keycode == KEY_F and not event.echo:
		_show_in_backpack()
	else:
		return
	get_viewport().set_input_as_handled()
