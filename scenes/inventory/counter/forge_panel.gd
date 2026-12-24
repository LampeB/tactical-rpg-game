extends "res://scenes/inventory/counter/counter_panel.gd"
## The inventory page at the smith's: the workbench in place of the stash. An
## item dropped on an ingredient is the one to melt; it stays where it is until
## the recipe is forged. What is forged goes to the stash or, in a dungeon, to a backpack.

## Something was forged, at this point of the screen.
signal forged(at: Vector2)

const _Bench := preload("res://scenes/crafting/forge_bench.gd")

var _station: CraftingStationData = null
var _lit_for: ItemData = null  ## item in hand the ingredients are lit for


func open_station(station: CraftingStationData) -> void:
	_station = station
	_refresh_all()


func setup_embedded(character_id: String) -> void:
	super(character_id)
	_clear_hover()


func _get_counter_name() -> String:
	return "Workbench"


func _make_counter() -> Control:
	var bench: VBoxContainer = _Bench.new()
	bench.recipe_selected.connect(func(_result: ItemData) -> void: _clear_hover())
	bench.slot_pointed.connect(_on_ingredient_pointed)
	bench.slot_left.connect(_on_ingredient_left)
	bench.forge_requested.connect(forge)
	return bench


## The search belongs to the stash: it ends when the workbench comes back.
func show_counter(shown: bool) -> void:
	if shown and _stash_panel.leave_search():
		_stash_panel.leave_search()  # a slot's list, then the words typed
	super(shown)
	_clear_hover()


func _on_filter_changed() -> void:
	super()
	if is_counter_shown():
		_grid_panel.set_filter(Callable())


## The search and the hero's slots list items: they open the stash.
func _focus_search() -> void:
	show_counter(false)
	super()


func _on_fitting_requested(categories: Array) -> void:
	super(categories)  # first, or the switch puts out the slot that was clicked
	if not categories.is_empty():
		show_counter(false)


func _refresh_all() -> void:
	super()
	_refresh_bench()


func _refresh_bench() -> void:
	if _station and not _drag.is_dragging():
		_counter.show_recipes(_station, _current_character_id)


func _on_stash_changed() -> void:
	super()
	_refresh_bench()


func _on_inventory_changed(character_id: String) -> void:
	super(character_id)
	_refresh_bench()


## With nothing under the cursor, what the recipe gives is told.
func _clear_hover() -> void:
	super()
	if _station and is_counter_shown() and not _drag.is_dragging():
		var result: ItemData = _counter.get_result()
		if result:
			_describe(result)


# ---------------------------------------------------------------------------
# Ingredients
# ---------------------------------------------------------------------------

func _on_ingredient_pointed(ingredient: CraftingIngredient, pick: CraftingSystem.Pick) -> void:
	if _drag.is_dragging():
		return
	_grid_panel.clear_ingredient_highlights()
	_grid_panel.highlight_matching_ingredient(ingredient)
	if pick:
		_describe(pick.item, pick.placed if pick.character_id == _current_character_id else null)


func _on_ingredient_left() -> void:
	_grid_panel.clear_ingredient_highlights()
	_on_hover_exited()


func _process(delta: float) -> void:
	super(delta)
	if _drag.item != _lit_for:
		_lit_for = _drag.item
		_counter.light_slots_for(_lit_for)


func _on_mouse_released(mouse_pos: Vector2 = get_global_mouse_position()) -> void:
	var slot: int = -1
	if is_counter_shown():
		slot = _counter.find_slot_for(_drag.item, mouse_pos)
	if slot == -1:
		super(mouse_pos)
		return
	var item: ItemData = _drag.item
	var placed: GridInventory.PlacedItem = _drag.source_placed
	_cancel_drag()  # it goes back to its place until it is melted
	_counter.choose(slot, item, placed)


func _end_drag() -> void:
	super()
	_clear_hover()


# ---------------------------------------------------------------------------
# Forging
# ---------------------------------------------------------------------------

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or not is_counter_shown() or _drag.is_dragging():
		return
	if event.is_action("move_down") or event.is_action("ui_down"):
		_counter.move_selection(1)
	elif event.is_action("move_up") or event.is_action("ui_up"):
		_counter.move_selection(-1)
	elif event.is_action("ui_accept") and not event.is_echo():
		forge()
	else:
		return
	get_viewport().set_input_as_handled()


## Melts the ingredients of the selected recipe. The result goes to the stash, even full
## (it would be lost otherwise); in a dungeon, to a backpack or on the ground.
func forge() -> void:
	if _drag.is_dragging() or not _counter.can_forge():
		return
	var result: ItemData = _counter.get_result()
	if result == null:
		DebugLogger.log_warn("Unknown result: %s" % _counter.recipe.result_item_id, "Crafting")
		return
	var changed: Array[String] = CraftingSystem.consume(_counter.picks, GameManager.party)
	var place: String = GameManager.party.receive(result, _current_character_id)
	if place.is_empty():
		GameManager.party.force_add_to_stash(result)
		place = GameManager.party.tell_store()
	EventBus.stash_changed.emit()
	for character_id in changed:
		EventBus.inventory_changed.emit(character_id)
	if GameManager.party.is_stash_closed:  # it may be in anyone's backpack
		EventBus.inventory_changed.emit("")
	EventBus.show_message.emit("%s forged: it is %s" % [result.display_name, place])
	AudioManager.play_sfx("level_up")
	forged.emit(_counter.global_position + Vector2(_counter.size.x / 2.0, _counter.size.y * 0.6))
