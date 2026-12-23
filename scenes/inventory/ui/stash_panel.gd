extends PanelContainer
## Scrollable list of items in the party's shared stash.

signal item_clicked(item: ItemData, index: int)
## Second click of a double click. When nothing listens it is a normal click.
signal item_double_clicked(item: ItemData, index: int)
## The type buttons or the search changed: matches() answers differently.
signal filter_changed()
signal item_hovered(item: ItemData, global_pos: Vector2)
signal item_exited()
signal item_use_requested(item: ItemData, index: int)
signal item_discard_requested(item: ItemData, index: int)
signal background_clicked()

const HeroSlots := preload("res://scenes/inventory/ui/hero_slots.gd")
const StashSlotScene: PackedScene = preload("res://scenes/inventory/ui/stash_slot.tscn")

## Filter words, in order. The item types with none (blueprints) always show.
const _FILTERS: Array[Array] = [
	["Weapons", Enums.ItemType.ACTIVE_TOOL],
	["Gear", Enums.ItemType.PASSIVE_GEAR],
	["Gems", Enums.ItemType.MODIFIER],
	["Items", Enums.ItemType.CONSUMABLE],
	["Materials", Enums.ItemType.MATERIAL],
]
const _SORTS: Array[Array] = [["Name", SortKey.NAME], ["Type", SortKey.TYPE], ["Rarity", SortKey.RARITY]]

enum SortKey { NONE, NAME, TYPE, RARITY }

## Session-persistent sort state shared across all StashPanel instances.
static var _sort_primary: SortKey = SortKey.NONE
static var _sort_ascending: bool = true

## No panel of its own: the list lies on the camp (game menu).
@export var bare: bool = false

## Item -> gold written on its tile (merchant).
var price_of := Callable()
## The prices are to pay: what the party cannot afford is written in red.
var for_sale: bool = false

var _search: String = ""
## Slot categories asked by the hero's slots, empty for all.
var _fitting: Array = []
var _type_buttons: Dictionary = {}  ## ItemType -> BrushButton
var _sort_buttons: Dictionary = {}  ## SortKey -> BrushButton
var _all_button: BrushButton
var _slots: Array = []
var _drop_highlighted: bool = false
var _label_prefix: String = "Stash"
var _show_max: bool = true
var _cached_stash: Array = []
var _cached_returnable: Dictionary = {}

# Filter state: which item types are visible
var _filter_active: Dictionary = {
	Enums.ItemType.ACTIVE_TOOL: true,
	Enums.ItemType.PASSIVE_GEAR: true,
	Enums.ItemType.MODIFIER: true,
	Enums.ItemType.CONSUMABLE: true,
	Enums.ItemType.MATERIAL: true,
}

@onready var _name_label: Label = $VBox/Header/StashLabel
@onready var _count_label: Label = $VBox/Header/CountLabel
@onready var _find: LineEdit = $VBox/Header/Find
@onready var _filter_row: HFlowContainer = $VBox/Filters
@onready var _sort_row: HFlowContainer = $VBox/Sorts
@onready var _item_list: HFlowContainer = $VBox/ScrollContainer/ItemList


func _ready() -> void:
	if bare:
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_name_label.add_theme_font_override("font", CampKit.TITLE)
	UIThemes.style_label(_name_label, 40 if bare else 30, DesignTokens.BONE)
	UIThemes.style_label(_count_label, 22 if bare else 18, DesignTokens.BONE_DIM)
	_count_label.add_theme_font_override("font", CampKit.READING)
	_find.text_changed.connect(_on_search_changed)
	_find.text_submitted.connect(func(_text: String) -> void: _find.release_focus())
	_build_buttons()
	_sync_filter_buttons()
	_update_sort_button_states()
	visibility_changed.connect(_on_visibility_changed)


func _build_buttons() -> void:
	_all_button = BrushButton.new("All")
	_all_button.pressed.connect(_on_all_pressed)
	_filter_row.add_child(_all_button)
	for i in range(_FILTERS.size()):
		var type: Enums.ItemType = _FILTERS[i][1]
		var button := BrushButton.new(_FILTERS[i][0])
		button.tooltip_text = "Right click: add or remove"
		button.pressed.connect(_on_filter_solo.bind(type))
		button.gui_input.connect(_on_filter_input.bind(type, button))
		_filter_row.add_child(button)
		_type_buttons[type] = button
	_sort_row.add_child(CampKit.label("Sort", 18, DesignTokens.BONE_DIM))
	for i in range(_SORTS.size()):
		var key: SortKey = _SORTS[i][1]
		var button := BrushButton.new(_SORTS[i][0], 18)
		button.pressed.connect(_on_sort_pressed.bind(key))
		_sort_row.add_child(button)
		_sort_buttons[key] = button


## True when the filters show this item.
func matches(item: ItemData) -> bool:
	if not _filter_active.get(item.item_type, true):
		return false
	if not _fitting.is_empty() and not HeroSlots.get_slot_category(item) in _fitting:
		return false
	return _search.is_empty() or item.display_name.containsn(_search)


## Lists only what takes one of these slots; empty lists everything again.
func show_fitting(categories: Array) -> void:
	_fitting = categories
	_find.clear()
	_search = ""
	for type in _filter_active:
		_filter_active[type] = true
	_apply_filters()


## The list is named elsewhere (counter_panel.gd): the search takes the room.
func hide_title() -> void:
	_name_label.visible = false


func is_showing_fitting() -> bool:
	return not _fitting.is_empty()


func focus_search() -> void:
	_find.grab_focus()
	_find.select_all()


## A click elsewhere gives the keys back to the screen, and keeps the search.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and _find.has_focus() \
			and not _find.get_global_rect().has_point(event.position):
		_find.release_focus()


## Leaves the search, and empties it. False when there was nothing to leave.
func leave_search() -> bool:
	if is_showing_fitting():
		show_fitting([])
		return true
	if not _find.has_focus() and _search.is_empty():
		return false
	_find.release_focus()
	_find.clear()
	_on_search_changed("")
	return true


func _on_search_changed(text: String) -> void:
	_search = text.strip_edges()
	_apply_filters()


func _apply_filters() -> void:
	_sync_filter_buttons()
	refresh(_cached_stash, _cached_returnable)
	filter_changed.emit()


func refresh(stash: Array, returnable_indices: Dictionary = {}) -> void:
	if not is_inside_tree():
		await ready

	# Cache stash data for re-filtering
	_cached_stash = stash
	_cached_returnable = returnable_indices

	# Clear existing slots
	for child in _item_list.get_children():
		child.queue_free()
	_slots.clear()

	# Build indexed list, applying filters
	var indexed: Array = []
	for i in range(stash.size()):
		var item: ItemData = stash[i]
		if not matches(item):
			continue
		indexed.append({"item": item, "index": i})

	# Sort if a sort key is active
	if _sort_primary != SortKey.NONE:
		indexed.sort_custom(_compare_items)

	# Create slot nodes
	var visible_count: int = indexed.size()
	for entry in indexed:
		var item: ItemData = entry.item
		var original_index: int = entry.index
		var is_returnable: bool = returnable_indices.has(original_index)
		var slot: PanelContainer = StashSlotScene.instantiate()
		_item_list.add_child(slot)
		slot.setup(item, original_index, is_returnable)
		if price_of.is_valid():
			var price: int = price_of.call(item)
			slot.show_price(price, not for_sale or price <= GameManager.gold)
		slot.clicked.connect(_on_slot_clicked.bind(item))
		if item_double_clicked.has_connections():
			slot.double_clicked.connect(func(at: int) -> void: item_double_clicked.emit(item, at))
		slot.hovered.connect(func(it: ItemData, pos: Vector2) -> void: item_hovered.emit(it, pos))
		slot.exited.connect(func() -> void: item_exited.emit())
		slot.use_requested.connect(_on_slot_use_requested.bind(item))
		slot.discard_requested.connect(_on_slot_discard_requested.bind(item))
		_slots.append(slot)

	_update_count_label(visible_count, stash.size())


func highlight_displaced_item(stash_index: int) -> void:
	## Highlights a specific stash slot to show it was just displaced from the inventory.
	for slot in _slots:
		if slot.index == stash_index:
			slot.modulate = Color(1.0, 0.85, 0.3, 1.0)  # Gold highlight
			break


func clear_displaced_highlights() -> void:
	## Removes displaced item highlights from all stash slots.
	for slot in _slots:
		slot.modulate = Color.WHITE


func highlight_drop_target(highlighted: bool) -> void:
	if highlighted == _drop_highlighted:
		return
	_drop_highlighted = highlighted
	if highlighted:
		var base: StyleBox = get_theme_stylebox("panel")
		var style: StyleBoxFlat
		if base is StyleBoxFlat:
			style = (base as StyleBoxFlat).duplicate() as StyleBoxFlat
		else:
			style = StyleBoxFlat.new()
			style.bg_color = Color.TRANSPARENT
			for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
				style.set_content_margin(side, base.get_margin(side))
		style.border_color = DesignTokens.MOSS
		style.set_border_width_all(2)
		add_theme_stylebox_override("panel", style)
	elif bare:
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	else:
		remove_theme_stylebox_override("panel")


func is_mouse_over() -> bool:
	return is_visible_in_tree() and get_global_rect().has_point(get_global_mouse_position())


func get_item_at_global_pos(pos: Vector2) -> Dictionary:
	if not $VBox/ScrollContainer.get_global_rect().has_point(pos):  # scrolled out of sight
		return {}
	for slot in _slots:
		if slot.get_global_rect().has_point(pos):
			return {"item": slot.item_data, "index": slot.index}
	return {}


func _on_slot_clicked(index: int, item: ItemData) -> void:
	item_clicked.emit(item, index)


func _on_slot_use_requested(index: int, item: ItemData) -> void:
	item_use_requested.emit(item, index)


func _on_slot_discard_requested(index: int, item: ItemData) -> void:
	item_discard_requested.emit(item, index)


func _gui_input(event: InputEvent) -> void:
	# Detect clicks on background (not handled by slots)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		background_clicked.emit()


func set_label_prefix(prefix: String, show_max: bool = true) -> void:
	_label_prefix = prefix
	_show_max = show_max


func _update_count_label(visible_count: int, total_count: int) -> void:
	_name_label.text = _label_prefix
	_count_label.text = "%d / %d" % [total_count, Constants.MAX_STASH_SLOTS] if _show_max \
		else str(total_count)
	if visible_count < total_count:
		_count_label.text += "  (%d shown)" % visible_count
	var full: bool = _show_max and total_count >= Constants.MAX_STASH_SLOTS
	_count_label.add_theme_color_override("font_color",
		DesignTokens.LOSS if full else DesignTokens.BONE_DIM)


# ════════════════════════════════════════════════════════════════════════════
#  Sorting
# ════════════════════════════════════════════════════════════════════════════

func _on_sort_pressed(key: SortKey) -> void:
	if _sort_primary == key:
		_sort_ascending = not _sort_ascending
	else:
		_sort_primary = key
		_sort_ascending = true
	_update_sort_button_states()
	refresh(_cached_stash, _cached_returnable)


## The order is shared by every list: one that comes back takes the current one.
func _on_visibility_changed() -> void:
	if is_visible_in_tree():
		_update_sort_button_states()
		refresh(_cached_stash, _cached_returnable)


func _update_sort_button_states() -> void:
	var arrow: String = " ▲" if _sort_ascending else " ▼"
	for i in range(_SORTS.size()):
		var key: SortKey = _SORTS[i][1]
		var lit: bool = _sort_primary == key
		_sort_buttons[key].light(lit)
		_sort_buttons[key].text = _SORTS[i][0] + (arrow if lit else "")


func _compare_items(a: Dictionary, b: Dictionary) -> bool:
	var item_a: ItemData = a.item
	var item_b: ItemData = b.item
	var result: int = _compare_by_key(item_a, item_b, _sort_primary)
	if result == 0:
		# Secondary tiebreakers
		match _sort_primary:
			SortKey.TYPE:
				# Same item_type → group by sub-category (sword/staff/helmet/etc.)
				result = int(item_a.category) - int(item_b.category)
				if result == 0:
					result = int(item_b.rarity) - int(item_a.rarity)
				if result == 0:
					result = item_a.display_name.naturalnocasecmp_to(item_b.display_name)
			SortKey.RARITY:
				result = item_a.display_name.naturalnocasecmp_to(item_b.display_name)
			SortKey.NAME:
				result = int(item_a.item_type) - int(item_b.item_type)
	if not _sort_ascending:
		return result > 0
	return result < 0


func _compare_by_key(a: ItemData, b: ItemData, key: SortKey) -> int:
	match key:
		SortKey.NAME:
			return a.display_name.naturalnocasecmp_to(b.display_name)
		SortKey.TYPE:
			return int(a.item_type) - int(b.item_type)
		SortKey.RARITY:
			return int(a.rarity) - int(b.rarity)
	return 0


# ════════════════════════════════════════════════════════════════════════════
#  Filtering
# ════════════════════════════════════════════════════════════════════════════

func _on_filter_solo(item_type: Enums.ItemType) -> void:
	# Left click: solo this filter
	_fitting = []
	for type in _filter_active.keys():
		_filter_active[type] = (type == item_type)
	_apply_filters()


func _on_filter_input(event: InputEvent, item_type: Enums.ItemType, btn: Button) -> void:
	# Right click: toggle this filter independently
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
		return
	var new_state: bool = not _filter_active[item_type]
	# Don't allow turning off the last active filter
	if not new_state:
		var active_count: int = 0
		for type in _filter_active:
			if _filter_active[type]:
				active_count += 1
		if active_count <= 1:
			return
	_filter_active[item_type] = new_state
	_apply_filters()
	btn.accept_event()


func _on_all_pressed() -> void:
	# Activate all filters
	_fitting = []
	for type in _filter_active.keys():
		_filter_active[type] = true
	_apply_filters()


func _sync_filter_buttons() -> void:
	## With every type shown, only "all" is lit; otherwise the shown types are.
	var all_active: bool = not _filter_active.values().has(false)
	_all_button.light(all_active and not is_showing_fitting())
	for type in _type_buttons:
		_type_buttons[type].light(_filter_active[type] and not all_active)


# ════════════════════════════════════════════════════════════════════════════
#  Upgrade Highlights
# ════════════════════════════════════════════════════════════════════════════

func highlight_upgradeable_items(dragged_item: ItemData) -> void:
	## Highlights stash items that can be upgraded with the dragged item
	if not dragged_item:
		clear_upgradeable_highlights()
		return

	for i in range(_slots.size()):
		var slot: PanelContainer = _slots[i]
		if slot.has_method("set_upgradeable_highlight"):
			var can_upgrade: bool = ItemUpgradeSystem.can_upgrade(dragged_item, slot.item_data)
			slot.set_upgradeable_highlight(can_upgrade)


func clear_upgradeable_highlights() -> void:
	## Clears all upgradeable highlights from stash slots
	for i in range(_slots.size()):
		var slot: PanelContainer = _slots[i]
		if slot.has_method("set_upgradeable_highlight"):
			slot.set_upgradeable_highlight(false)
