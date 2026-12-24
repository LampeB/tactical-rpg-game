extends Control
## Inventory page of the game menu: the backpack in the middle, the item under
## the cursor and the stash on the right, with drag and drop. In a dungeon the stash is
## closed, and its list shows what lies in the room (Party.get_store()).
## counter_panel.gd extends it with a second list in place of the stash.

## The stats the hero would have with the dragged item where the cursor is.
signal stats_previewed(entity: CombatEntity)
signal preview_ended()
## An item landed in the backpack, at this point of the screen.
signal item_landed(at: Vector2)

const _HeroSlots := preload("res://scenes/inventory/ui/hero_slots.gd")
const _NO_CELL := Vector2i(-999, -999)
## Pixels to travel before a drop in the stash can merge: once an item is
## lifted, its twin may slide under the cursor.
const _MERGE_TRAVEL := 40.0

@onready var _grid_area: Control = $GridArea
@onready var _grid_panel: Control = $GridArea/GridCentering/GridPanel
@onready var _stash_panel: PanelContainer = $RightPanel/StashPanel
@onready var _item_tooltip: PanelContainer = $RightPanel/ItemTooltip
@onready var _drag_preview: Control = $DragLayer/DragPreview

var _current_character_id: String = ""
var _hero_slots: Control
var _drag := InventoryDragState.new()
var _discard_dialog: ConfirmationDialog
## Why the dragged item cannot go under the cursor, "" when it can.
var _refusal: String = ""
## The item to discard: the same item can be both in the backpack and in the stash.
var _pending_discard_placed: GridInventory.PlacedItem = null
var _pending_discard_index: int = -1
var _drag_from := Vector2.ZERO
var _drag_travelled: bool = false
## The Esc that closed the discard dialog is still down.
var _dialog_esc: bool = false


func _ready() -> void:
	_grid_panel.space_source = _grid_area
	_item_tooltip.embedded = true
	_item_tooltip.bare = true

	_hero_slots = _HeroSlots.new()
	add_child(_hero_slots)
	_hero_slots.item_pointed.connect(_on_slot_pointed)
	_hero_slots.fitting_requested.connect(_on_fitting_requested)

	# Grid interaction
	_grid_panel.cell_clicked.connect(_on_grid_cell_clicked)
	_grid_panel.cell_pressed.connect(_on_grid_cell_pressed)
	_grid_panel.cell_released.connect(_on_grid_cell_released)
	_grid_panel.cell_hovered.connect(_on_grid_cell_hovered)
	_grid_panel.cell_exited.connect(_on_hover_exited)
	_grid_panel.cell_double_clicked.connect(_on_grid_cell_double_clicked)

	# Stash interaction
	_stash_panel.item_double_clicked.connect(_on_stash_item_double_clicked)
	_stash_panel.item_use_requested.connect(_on_stash_item_use_requested)
	_stash_panel.filter_changed.connect(_on_filter_changed)
	if GameManager.party:
		_stash_panel.refresh(GameManager.party.get_store())
	_stash_panel.item_clicked.connect(_on_stash_item_clicked)
	_stash_panel.item_hovered.connect(_on_stash_item_hovered)
	_stash_panel.item_exited.connect(_on_hover_exited)
	_stash_panel.background_clicked.connect(_on_stash_background_clicked)

	_discard_dialog = ConfirmationDialog.new()
	_discard_dialog.title = "Discard Item"
	_discard_dialog.confirmed.connect(_on_discard_confirmed)
	_discard_dialog.canceled.connect(func() -> void: _dialog_esc = Input.is_key_pressed(KEY_ESCAPE))
	add_child(_discard_dialog)

	EventBus.inventory_changed.connect(_on_inventory_changed)
	EventBus.stash_changed.connect(_on_stash_changed)


func _notification(what: int) -> void:
	# Closed or left with an item in hand: it goes back where it was.
	if what == NOTIFICATION_VISIBILITY_CHANGED and _drag.is_dragging() \
			and not is_visible_in_tree():
		_cancel_drag()


func setup_embedded(character_id: String) -> void:
	if _drag.is_dragging():
		_cancel_drag()
	_current_character_id = character_id
	_item_tooltip.locked = false
	_item_tooltip.show_empty_state()
	_refresh_all()


func _refresh_all() -> void:
	_name_store()
	var inv: GridInventory = _inventory()
	if inv:
		_grid_panel.setup(inv)
		_refresh_slots()
	if GameManager.party:
		_stash_panel.refresh(GameManager.party.get_store())


## The list is the stash, or the ground of the room in a dungeon.
func _name_store() -> void:
	if GameManager.party:
		_stash_panel.set_label_prefix(_get_store_name(), not GameManager.party.is_stash_closed)


func _get_store_name() -> String:
	return "On the ground" if GameManager.party.is_stash_closed else "Stash"


func _refresh_slots() -> void:
	var inv: GridInventory = _inventory()
	if inv:
		_hero_slots.show_slots(inv, _drag.item)


## The backpack opens: cells, then items.
func play_entrance() -> void:
	_grid_panel.play_entrance()


## Lights an item and its links as if the cursor were on it, until it moves.
func point_at(placed: GridInventory.PlacedItem) -> void:
	await get_tree().process_frame  # the cell size is settled one frame later
	if not is_visible_in_tree():
		return
	_grid_panel.show_hover_feedback(placed)
	_describe(placed.item_data, placed)


## Esc: puts down the item in hand, or leaves the search. False: nothing to undo.
func handle_back() -> bool:
	if _dialog_esc:
		_dialog_esc = false
		return true
	if _drag.is_dragging():
		_cancel_drag()
		return true
	return _shown_list().leave_search()


## The list the search and the slots act on.
func _shown_list() -> PanelContainer:
	return _stash_panel


func _focus_search() -> void:
	_shown_list().focus_search()


## Tells about an item, compared with what the hero wears.
func _describe(item: ItemData, placed: GridInventory.PlacedItem = null) -> void:
	_item_tooltip.show_for_item(item, placed, _inventory(), get_global_mouse_position())


func _describe_held() -> void:
	_item_tooltip.show_for_item(_drag.item)


func _inventory() -> GridInventory:
	return GameManager.party.grid_inventories.get(_current_character_id) if GameManager.party else null


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	# CTRL hold locks the tooltip on the currently displayed item; release clears it
	if event is InputEventKey and event.keycode == KEY_CTRL:
		_item_tooltip.locked = event.pressed
		if not event.pressed:
			_clear_hover()

	if not is_visible_in_tree():
		return
	if not _drag.is_dragging():
		if event is InputEventKey and event.is_pressed() and not event.echo and event.keycode == KEY_F \
				and not TutorialManager.is_showing() and not get_viewport().gui_get_focus_owner() is LineEdit:
			_focus_search()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("rotate_item"):
		_rotate_dragged_item()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.is_pressed() and event.keycode == KEY_DELETE:
		_ask_to_discard_dragged()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_rotate_dragged_item()
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if _drag.is_same_frame_release(Engine.get_process_frames()):
				return
			_on_mouse_released()
			get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if _drag.is_dragging():
		_update_drag_preview()


func _on_mouse_released(mouse_pos: Vector2 = get_global_mouse_position()) -> void:
	var over_grid: bool = _grid_panel.get_global_rect().has_point(mouse_pos)
	var over_stash: bool = _is_over(_stash_panel, mouse_pos)
	if over_grid:
		_drop_on_cell(_grid_panel.world_to_grid(mouse_pos))
	elif _hero_slots.takes_held_at(mouse_pos):
		_drop_at_best_place()
	elif over_stash and _merge_in_stash(_stash_panel.get_item_at_global_pos(mouse_pos)):
		return
	elif over_stash and _drag.source != InventoryDragState.Source.STASH:
		_return_to_stash()
		if _drag.is_dragging():  # the stash is full
			_cancel_drag()
	else:  # from the stash to the stash: it keeps its place in the list
		_cancel_drag()


func _is_over(control: Control, at: Vector2 = get_global_mouse_position()) -> bool:
	return control.is_visible_in_tree() and control.get_global_rect().has_point(at)


# ---------------------------------------------------------------------------
# Grid Interaction
# ---------------------------------------------------------------------------

func _on_grid_cell_clicked(grid_pos: Vector2i, button: int) -> void:
	if button == MOUSE_BUTTON_RIGHT:
		_use_from_backpack(grid_pos)
		return
	if button != MOUSE_BUTTON_LEFT:
		return
	var inv: GridInventory = _inventory()
	if not inv:
		return
	if not _drag.is_dragging() and not inv.grid_template.is_cell_active(grid_pos):
		var char_data: CharacterData = GameManager.party.roster.get(_current_character_id)
		if char_data and not char_data.backpack_tiers.is_empty():
			var state := GameManager.party.get_or_init_backpack_state(char_data)
			if BackpackUpgradeSystem.get_purchasable_cells(char_data, state).has(grid_pos):
				if GameManager.buy_backpack_cell(_current_character_id, grid_pos):
					_grid_panel.refresh()


func _on_grid_cell_pressed(grid_pos: Vector2i, button: int) -> void:
	_stash_panel.clear_displaced_highlights()
	if button != MOUSE_BUTTON_LEFT or _drag.is_dragging():
		return
	var inv: GridInventory = _inventory()
	if not inv:
		return
	var placed: GridInventory.PlacedItem = inv.get_item_at(grid_pos)
	if placed:
		_start_drag_from_grid(placed, grid_pos)


func _on_grid_cell_released(grid_pos: Vector2i, button: int) -> void:
	if button != MOUSE_BUTTON_LEFT or not _drag.is_dragging():
		return
	_drop_on_cell(grid_pos)


## Drops the item in hand with the cursor on `cell`: merged with the twin that is
## there, or placed. It goes back where it was when it can do neither.
func _drop_on_cell(cell: Vector2i) -> void:
	var twin: GridInventory.PlacedItem = _twin_at(cell)
	if twin == null:
		_try_place_item(cell - _drag_preview.get_center_cell_offset())
	elif ItemUpgradeSystem.has_catalyst(GameManager.party.list_reachable(), _drag.item.rarity, _drag.item.item_type):
		_perform_item_upgrade(_inventory(), twin)
	else:
		EventBus.show_message.emit("Requires "
			+ ItemUpgradeSystem.get_catalyst_name(_drag.item.rarity, _drag.item.item_type))
	if _drag.is_dragging():
		_cancel_drag()


## The item at `cell` of the backpack when the one in hand merges with it.
func _twin_at(cell: Vector2i) -> GridInventory.PlacedItem:
	var placed: GridInventory.PlacedItem = _inventory().get_item_at(cell) if _inventory() else null
	return placed if placed and ItemUpgradeSystem.can_upgrade(_drag.item, placed.item_data) else null


func _on_grid_cell_hovered(grid_pos: Vector2i) -> void:
	var inv: GridInventory = _inventory()
	if not inv:
		return
	if _drag.is_dragging():
		return
	var placed: GridInventory.PlacedItem = inv.get_item_at(grid_pos)
	if placed:
		_grid_panel.show_hover_feedback(placed)
		_describe(placed.item_data, placed)
	elif not inv.grid_template.is_cell_active(grid_pos):
		var char_data: CharacterData = GameManager.party.roster.get(_current_character_id)
		if char_data and not char_data.backpack_tiers.is_empty():
			var state := GameManager.party.get_or_init_backpack_state(char_data)
			if BackpackUpgradeSystem.get_purchasable_cells(char_data, state).has(grid_pos):
				var cost := BackpackUpgradeSystem.get_next_cell_cost(char_data, state)
				_grid_panel.set_cell_purchasable(grid_pos)
				_item_tooltip.show_for_cell_purchase(cost, GameManager.gold >= cost, get_global_mouse_position())
				return
		_clear_hover()
	else:
		_clear_hover()


func _on_slot_pointed(placed: GridInventory.PlacedItem) -> void:
	if _drag.is_dragging():
		return
	if placed:
		_grid_panel.show_hover_feedback(placed)
		_describe(placed.item_data, placed)
	else:
		_clear_hover()


func _on_fitting_requested(categories: Array) -> void:
	_shown_list().show_fitting(categories)


func _on_filter_changed() -> void:
	_grid_panel.set_filter(_shown_list().matches)
	if not _shown_list().is_showing_fitting():
		_hero_slots.forget_listed()
	_refresh_slots()


func _on_hover_exited() -> void:
	if not _drag.is_dragging():
		_clear_hover()


func _clear_hover() -> void:
	_grid_panel.clear_hover_feedback()
	_item_tooltip.hide_tooltip()


# ---------------------------------------------------------------------------
# Stash Interaction
# ---------------------------------------------------------------------------

func _on_stash_item_clicked(item: ItemData, index: int) -> void:
	_stash_panel.clear_displaced_highlights()
	if _drag.is_dragging():
		if not _merge_in_stash({"item": item, "index": index}):
			_return_to_stash()
	else:
		_start_drag_from_stash(item, index)


func _on_stash_item_hovered(item: ItemData, _global_pos: Vector2) -> void:
	if not _drag.is_dragging():
		_describe(item)


func _on_stash_background_clicked() -> void:
	if _drag.is_dragging():
		_return_to_stash()


## Asks before discarding `placed`, or the item at `index` of the stash when null.
func _ask_to_discard(item: ItemData, placed: GridInventory.PlacedItem, index: int) -> void:
	_pending_discard_placed = placed
	_pending_discard_index = index
	_discard_dialog.dialog_text = "Discard %s? This cannot be undone." % item.display_name
	_discard_dialog.popup_centered()


func _on_discard_confirmed() -> void:
	if _pending_discard_placed:
		_inventory().remove_item(_pending_discard_placed)
		EventBus.inventory_changed.emit(_current_character_id)
	else:
		GameManager.party.get_store().remove_at(_pending_discard_index)
		EventBus.stash_changed.emit()


func _on_stash_changed() -> void:
	if GameManager.party:
		_stash_panel.refresh(GameManager.party.get_store())


func _on_inventory_changed(_char_id: String) -> void:
	_grid_panel.refresh()
	_refresh_slots()


# ---------------------------------------------------------------------------
# Double click, right click, Delete
# ---------------------------------------------------------------------------

## From the backpack to the stash.
func _on_grid_cell_double_clicked(grid_pos: Vector2i) -> void:
	var inv: GridInventory = _inventory()
	var placed: GridInventory.PlacedItem = inv.get_item_at(grid_pos) if inv else null
	if placed and not _drag.is_dragging():
		_start_drag_from_grid(placed, grid_pos)
		_return_to_stash()
		if _drag.is_dragging():  # the stash is full
			_cancel_drag()


## From the stash to its best place in the backpack.
func _on_stash_item_double_clicked(item: ItemData, index: int) -> void:
	var inv: GridInventory = _inventory()
	if inv == null or _drag.is_dragging():
		return
	var place: Dictionary = ItemPlacer.find_best(inv, item)
	if place.is_empty():
		EventBus.show_message.emit(ItemPlacer.explain_refusal(inv, item))
		AudioManager.play_sfx("error_invalid")
		return
	_start_drag_from_stash(item, index)
	_drag.rotation = place["rotation"]
	_put_down(inv, place["pos"])


## Dropped on a slot of the hero: the backpack takes it where it fits best.
func _drop_at_best_place() -> void:
	var inv: GridInventory = _inventory()
	var place: Dictionary = ItemPlacer.find_best(inv, _drag.item)
	if place.is_empty():
		EventBus.show_message.emit(ItemPlacer.explain_refusal(inv, _drag.item))
		_cancel_drag()
		return
	_drag.rotation = place["rotation"]
	_put_down(inv, place["pos"])


func _use_from_backpack(grid_pos: Vector2i) -> void:
	var inv: GridInventory = _inventory()
	var placed: GridInventory.PlacedItem = inv.get_item_at(grid_pos) if inv else null
	if placed and _use(placed.item_data):
		inv.remove_item(placed)
		EventBus.inventory_changed.emit(_current_character_id)


func _on_stash_item_use_requested(item: ItemData, index: int) -> void:
	if _use(item):
		GameManager.party.get_store().remove_at(index)
		EventBus.stash_changed.emit()
		EventBus.inventory_changed.emit(_current_character_id)


func _use(item: ItemData) -> bool:
	if _drag.is_dragging() or not ItemUse.can_use(item):
		return false
	var result: Dictionary = ItemUse.use_on(item, _current_character_id)
	EventBus.show_message.emit(result["message"])
	AudioManager.play_sfx("heal_spell" if result["used"] else "error_invalid")
	return result["used"]


## The item goes back to its place first: "Cancel" then has nothing to undo.
func _ask_to_discard_dragged() -> void:
	var item: ItemData = _drag.item
	var placed: GridInventory.PlacedItem = _drag.source_placed
	var index: int = _drag.source_stash_index
	_cancel_drag()
	_ask_to_discard(item, placed, index)


# ---------------------------------------------------------------------------
# Drag & Drop
# ---------------------------------------------------------------------------

func _start_drag_from_grid(placed: GridInventory.PlacedItem, clicked_pos: Vector2i = Vector2i(-1, -1)) -> void:
	var inv: GridInventory = _inventory()
	if not inv:
		return
	_drag.start_from_grid(placed, Engine.get_process_frames())
	_start_travel()
	inv.remove_item(placed)
	_grid_panel.refresh()
	_refresh_slots()

	var anchor: Vector2i = Vector2i(-1, -1)
	if clicked_pos != Vector2i(-1, -1):
		anchor = clicked_pos - placed.grid_position
	_drag_preview.cell_size = _grid_panel.cell_size
	_drag_preview.setup(_drag.item, _drag.rotation, anchor)

	AudioManager.play_sfx("item_pickup")


func _start_drag_from_stash(item: ItemData, index: int) -> void:
	_drag.start_from_stash(item, index, Engine.get_process_frames())
	GameManager.party.get_store().remove_at(index)
	_stash_panel.refresh(GameManager.party.get_store())
	_show_lifted()


## The item just taken from a list follows the cursor.
func _show_lifted() -> void:
	_start_travel()
	_item_tooltip.hide_tooltip()

	_drag_preview.cell_size = _grid_panel.cell_size
	_drag_preview.setup(_drag.item, _drag.rotation)
	_refresh_slots()

	AudioManager.play_sfx("item_pickup")


func _start_travel() -> void:
	_drag_from = get_global_mouse_position()
	_drag_travelled = false


func _try_place_item(grid_pos: Vector2i) -> void:
	var inv: GridInventory = _inventory()
	if not inv:
		return

	if inv.can_place(_drag.item, grid_pos, _drag.rotation):
		_put_down(inv, grid_pos)
		return

	# Displacement
	var blockers: Array = inv.get_blocking_items(_drag.item, grid_pos, _drag.rotation)
	if blockers.is_empty():
		return
	for bi in range(blockers.size()):
		inv.remove_item(blockers[bi])
	var item: ItemData = _drag.item
	var placed: GridInventory.PlacedItem = inv.place_item(item, grid_pos, _drag.rotation)
	if not placed:
		for bi in range(blockers.size()):
			inv.restore_item(blockers[bi])
		return

	var first_displaced_idx: int = GameManager.party.get_store().size()
	for bi in range(blockers.size()):
		GameManager.party.get_store().append(blockers[bi].item_data)

	_end_drag()
	_grid_panel.refresh()
	_stash_panel.refresh(GameManager.party.get_store())
	for di in range(blockers.size()):
		_stash_panel.highlight_displaced_item(first_displaced_idx + di)
	_announce_landing(placed)
	EventBus.item_placed.emit(_current_character_id, item, grid_pos)
	EventBus.inventory_changed.emit(_current_character_id)
	EventBus.stash_changed.emit()


## Places the item in hand on free cells.
func _put_down(inv: GridInventory, grid_pos: Vector2i) -> void:
	var item: ItemData = _drag.item
	var was_from_stash: bool = (_drag.source == InventoryDragState.Source.STASH)
	var moved: bool = _drag.source != InventoryDragState.Source.GRID or grid_pos != _drag.source_pos \
		or _drag.rotation != _drag.source_rotation
	var placed: GridInventory.PlacedItem = inv.place_item(item, grid_pos, _drag.rotation)
	if not placed:
		return
	_end_drag()
	_grid_panel.refresh()
	if moved:
		_announce_landing(placed)
	EventBus.item_placed.emit(_current_character_id, item, grid_pos)
	EventBus.inventory_changed.emit(_current_character_id)
	if was_from_stash:
		EventBus.stash_changed.emit()


func _announce_landing(placed: GridInventory.PlacedItem) -> void:
	item_landed.emit(_grid_panel.get_item_center(placed))


func _perform_item_upgrade(inv: GridInventory, target_placed: GridInventory.PlacedItem) -> void:
	var from_rarity: Enums.Rarity = target_placed.item_data.rarity
	var from_type: Enums.ItemType = target_placed.item_data.item_type
	var store_changed: bool = _drag.source == InventoryDragState.Source.STASH \
		or not ItemUpgradeSystem.requires_catalyst(from_rarity, from_type).is_empty()
	var upgraded_item: ItemData = ItemUpgradeSystem.create_upgraded_item(target_placed.item_data)
	_consume_catalyst(from_rarity, from_type)
	inv.remove_item(target_placed)
	target_placed.item_data = upgraded_item
	inv.restore_item(target_placed)
	_end_drag()
	_grid_panel.refresh()
	EventBus.inventory_changed.emit(_current_character_id)
	if store_changed:
		EventBus.stash_changed.emit()


## From the store, else from a backpack of the squad (a dungeon: the stash is closed).
func _consume_catalyst(rarity: Enums.Rarity, type: Enums.ItemType) -> void:
	var party: Party = GameManager.party
	if ItemUpgradeSystem.consume_catalyst(party.get_store(), rarity, type):
		return
	var needed: String = ItemUpgradeSystem.requires_catalyst(rarity, type)
	var carried: Dictionary = party.find_carried(func(item: ItemData) -> bool: return item.id == needed)
	party.grid_inventories[carried["hero_id"]].remove_item(carried["placed"])
	EventBus.inventory_changed.emit(carried["hero_id"])


## shop_panel.gd: an unpaid good does not.
func _merges_in_stash() -> bool:
	return true


## Merges the item in hand with its twin in the stash (`slot`: item, index).
## False when they do not merge; without the catalyst the item goes back.
func _merge_in_stash(slot: Dictionary) -> bool:
	var twin: ItemData = slot.get("item") as ItemData
	if twin == null or not _merges_in_stash() or not _drag_travelled \
			or not ItemUpgradeSystem.can_upgrade(_drag.item, twin):
		return false
	if ItemUpgradeSystem.has_catalyst(GameManager.party.list_reachable(), twin.rarity, twin.item_type):
		_perform_stash_upgrade(twin, slot["index"])
	else:
		EventBus.show_message.emit("Requires "
			+ ItemUpgradeSystem.get_catalyst_name(twin.rarity, twin.item_type))
		_cancel_drag()
	return true


func _perform_stash_upgrade(target_item: ItemData, target_index: int) -> void:
	var upgraded_item: ItemData = ItemUpgradeSystem.create_upgraded_item(target_item)
	GameManager.party.get_store().remove_at(target_index)
	if not GameManager.party.add_to_store(upgraded_item):
		GameManager.party.force_add_to_store(upgraded_item)
	_consume_catalyst(target_item.rarity, target_item.item_type)
	_finish_drag_to_stash()


func _return_to_stash() -> void:
	if not _drag.item:
		return
	if not GameManager.party.add_to_store(_drag.item):
		EventBus.show_message.emit("Stash is full!")
		return
	_finish_drag_to_stash()


## The dragged item is now in the stash: it may have left the backpack.
func _finish_drag_to_stash() -> void:
	var from_backpack: bool = _drag.source == InventoryDragState.Source.GRID
	_end_drag()
	_stash_panel.refresh(GameManager.party.get_store())
	if from_backpack:
		EventBus.inventory_changed.emit(_current_character_id)
	EventBus.stash_changed.emit()


func _cancel_drag() -> void:
	if not _drag.item:
		_end_drag()
		return
	if _drag.source == InventoryDragState.Source.GRID:
		var inv: GridInventory = _inventory()
		if inv:
			inv.restore_item(_drag.source_placed)
			_grid_panel.refresh()
	elif _drag.source == InventoryDragState.Source.STASH:
		GameManager.party.get_store().insert(mini(_drag.source_stash_index, GameManager.party.get_store().size()), _drag.item)
		_stash_panel.refresh(GameManager.party.get_store())
	else:
		_put_back_on_counter()
	_end_drag()


## counter_panel.gd: the item in hand goes back where it was on the counter.
func _put_back_on_counter() -> void:
	pass


func _rotate_dragged_item() -> void:
	if not _drag.item:
		return
	_drag.rotate_cw()
	_drag_preview.rotate_cw()
	_drag.last_preview_grid_pos = _NO_CELL - Vector2i.ONE  # shown again next frame
	EventBus.item_rotated.emit(_current_character_id, _drag.item)


func _update_drag_preview() -> void:
	_stash_panel.highlight_drop_target(_stash_panel.is_mouse_over())
	var inv: GridInventory = _inventory()
	if not inv or not _drag.item:
		return

	var mouse_pos: Vector2 = get_global_mouse_position()
	var over_active: bool = false
	if _grid_panel.get_global_rect().has_point(mouse_pos) and _drag.item.shape:
		var grid_pos: Vector2i = _grid_panel.world_to_grid(mouse_pos) - _drag_preview.get_center_cell_offset()
		var shape_cells: Array[Vector2i] = _drag.item.shape.get_rotated_cells(_drag.rotation)
		for sc in shape_cells:
			var target: Vector2i = grid_pos + sc
			if inv.grid_template.is_cell_active(target):
				over_active = true
				break

	_drag_preview.set_reach_visible(not over_active)
	var twin: GridInventory.PlacedItem = null
	if _grid_panel.get_global_rect().has_point(mouse_pos):
		twin = _twin_at(_grid_panel.world_to_grid(mouse_pos))
	var target: Vector2i = _NO_CELL
	if over_active and twin == null:
		target = _grid_panel.world_to_grid(mouse_pos) - _drag_preview.get_center_cell_offset()
	if target != _drag.last_preview_grid_pos:
		_drag.last_preview_grid_pos = target
		_preview_at(inv, target)

	_grid_panel.highlight_upgradeable_items(_drag.item)
	if _merges_in_stash():
		_stash_panel.highlight_upgradeable_items(_drag.item)

	var merge_candidate: ItemData = twin.item_data if twin else null
	_drag_travelled = _drag_travelled or mouse_pos.distance_to(_drag_from) > _MERGE_TRAVEL
	if not merge_candidate and _merges_in_stash() and _drag_travelled and _stash_panel.is_mouse_over():
		var slot_info: Dictionary = _stash_panel.get_item_at_global_pos(mouse_pos)
		var stash_item: ItemData = slot_info.get("item") as ItemData
		if stash_item and ItemUpgradeSystem.can_upgrade(_drag.item, stash_item):
			merge_candidate = stash_item
	if merge_candidate:
		_item_tooltip.show_merge_preview(_drag.item, GameManager.party.list_reachable(), get_global_mouse_position())
	elif _refusal.is_empty():
		_describe_held()
	else:
		_item_tooltip.show_refusal(_drag.item, _refusal)


## Colours the cells under the dragged item, and announces the stats it would give.
func _preview_at(inv: GridInventory, target: Vector2i) -> void:
	_refusal = ""
	if target == _NO_CELL:
		_grid_panel.clear_placement_preview()
		preview_ended.emit()
		return
	_grid_panel.show_placement_preview(_drag.item, target, _drag.rotation)
	var entity: CombatEntity = _entity_with(inv, target)
	if entity:
		stats_previewed.emit(entity)
	else:
		_refusal = _grid_panel.last_failure_reason
		if _refusal.is_empty():
			_refusal = "It cannot replace what is here"
		preview_ended.emit()


## The hero with the dragged item at `target` in place of what is there, or
## null when it cannot go there. Tried on a copy of the backpack.
func _entity_with(inv: GridInventory, target: Vector2i) -> CombatEntity:
	var blockers: Array = inv.get_blocking_items(_drag.item, target, _drag.rotation)
	var trial := GridInventory.new(inv.grid_template)
	trial.commands_plants = inv.commands_plants
	for placed in inv.get_all_placed_items():
		if not placed in blockers:
			trial.restore_item(placed)
	if trial.place_item(_drag.item, target, _drag.rotation) == null:
		return null
	return HeroStats.entity_of(_current_character_id, trial)


func _end_drag() -> void:
	_drag.reset()
	_refusal = ""
	preview_ended.emit()
	_item_tooltip.hide_tooltip()
	_drag_preview.hide_preview()
	_stash_panel.highlight_drop_target(false)
	_stash_panel.clear_upgradeable_highlights()
	_grid_panel.clear_upgradeable_highlights()
	_grid_panel.clear_placement_preview()
	_refresh_slots()
