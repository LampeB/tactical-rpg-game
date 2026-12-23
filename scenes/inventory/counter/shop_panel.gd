extends "res://scenes/inventory/counter/counter_panel.gd"
## The inventory page at a merchant's: the stall in place of the stash. An item
## dropped on the stall is sold; a good dropped in the backpack or in the stash
## is bought. A double click does it at once.

## Gold won (sale) or spent (purchase, below zero), at this point of the screen.
signal traded(gold: int, at: Vector2)

const _StashPanelScene := preload("res://scenes/inventory/ui/stash_panel.tscn")

var _visit: ShopVisit = null


func open_visit(visit: ShopVisit) -> void:
	_visit = visit
	_counter.price_of = visit.get_buy_price
	_stash_panel.price_of = visit.get_sell_price
	_refresh_all()


func _get_counter_name() -> String:
	return "Stall"


func _make_counter() -> Control:
	var stall: PanelContainer = _StashPanelScene.instantiate()
	stall.bare = true
	stall.for_sale = true
	stall.set_label_prefix("Stall", false)
	stall.item_clicked.connect(_on_good_clicked)
	stall.item_double_clicked.connect(_on_good_double_clicked)
	stall.item_hovered.connect(_on_stash_item_hovered)
	stall.item_exited.connect(_on_hover_exited)
	stall.filter_changed.connect(_on_filter_changed)
	stall.ready.connect(stall.hide_title)
	EventBus.gold_changed.connect(func(_gold: int) -> void: _refresh_stall())
	return stall


func _shown_list() -> PanelContainer:
	return _counter if is_counter_shown() else _stash_panel


func _refresh_all() -> void:
	super()
	_refresh_stall()


func _refresh_stall() -> void:
	if _visit:
		_counter.refresh(_visit.goods, _visit.list_sold())


# ---------------------------------------------------------------------------
# Prices
# ---------------------------------------------------------------------------

func _describe(item: ItemData, placed: GridInventory.PlacedItem = null) -> void:
	var good: bool = placed == null and item in _visit.goods and is_counter_shown()
	_tell_price(item, placed, _inventory(), good)


func _describe_held() -> void:
	_tell_price(_drag.item, null, null, _is_buying())


func _tell_price(item: ItemData, placed: GridInventory.PlacedItem, compared: GridInventory,
		good: bool) -> void:
	var price: int = _visit.get_buy_price(item) if good else _visit.get_sell_price(item)
	_item_tooltip.show_for_item(item, placed, compared, get_global_mouse_position(), price,
		"Buy" if good else "Sell")


# ---------------------------------------------------------------------------
# Buying
# ---------------------------------------------------------------------------

func _is_buying() -> bool:
	return _drag.source == InventoryDragState.Source.COUNTER


func _on_good_clicked(good: ItemData, index: int) -> void:
	if _drag.is_dragging():
		_drop_on_stall()
		return
	_drag.start_from_counter(good, index, Engine.get_process_frames())
	_visit.goods.remove_at(index)
	_refresh_stall()
	_show_lifted()


## Bought for its best place in the backpack, or for the stash when none fits.
func _on_good_double_clicked(good: ItemData, index: int) -> void:
	var inv: GridInventory = _inventory()
	if inv == null or _drag.is_dragging():
		return
	var place: Dictionary = ItemPlacer.find_best(inv, good)
	_on_good_clicked(good, index)
	if place.is_empty():
		_return_to_stash()
		if not _drag.is_dragging():
			EventBus.show_message.emit("%s goes to the stash" % good.display_name)
	elif _pay():
		_drag.rotation = place["rotation"]
		_put_down(inv, place["pos"])
	if _drag.is_dragging():
		_cancel_drag()


func _drop_on_cell(cell: Vector2i) -> void:
	if _is_buying() and (not _can_land(cell) or not _pay()):
		_cancel_drag()
		return
	super(cell)


func _drop_at_best_place() -> void:
	if _is_buying() and not ItemPlacer.find_best(_inventory(), _drag.item).is_empty() and not _pay():
		_cancel_drag()
		return
	super()


## Nothing is paid for a good that would not stay where it is dropped.
func _can_land(cell: Vector2i) -> bool:
	var twin: GridInventory.PlacedItem = _twin_at(cell)
	if twin:
		var rarity: Enums.Rarity = twin.item_data.rarity
		var type: Enums.ItemType = twin.item_data.item_type
		var merges: bool = ItemUpgradeSystem.has_catalyst(GameManager.party.stash, rarity, type)
		if not merges:
			EventBus.show_message.emit("Requires " + ItemUpgradeSystem.get_catalyst_name(rarity, type))
		return merges
	return _inventory() != null \
		and _entity_with(_inventory(), cell - _drag_preview.get_center_cell_offset()) != null


func _return_to_stash() -> void:
	if _is_buying():
		if GameManager.party.stash.size() >= Constants.MAX_STASH_SLOTS:
			EventBus.show_message.emit("Stash is full!")
			return
		if not _pay():
			return
	super()


## A good never merges in the stash: it is stored beside its twin.
func _merge_in_stash(slot: Dictionary) -> bool:
	return false if _is_buying() else super(slot)


## Pays for the good in hand, which is then the party's.
func _pay() -> bool:
	var price: int = _visit.get_buy_price(_drag.item)
	if not _visit.pay_for(_drag.item):
		EventBus.show_message.emit("Not enough gold: it costs %d" % price)
		AudioManager.play_sfx("error_invalid")
		return false
	_drag.own(GameManager.party.stash.size())
	traded.emit(-price, get_global_mouse_position())
	return true


## A good is not the party's to discard: it goes back on the stall.
func _ask_to_discard_dragged() -> void:
	if _is_buying():
		_cancel_drag()
	else:
		super()


func _put_back_on_counter() -> void:
	_visit.goods.insert(mini(_drag.source_stash_index, _visit.goods.size()), _drag.item)
	_refresh_stall()


# ---------------------------------------------------------------------------
# Selling
# ---------------------------------------------------------------------------

func _on_grid_cell_double_clicked(grid_pos: Vector2i) -> void:
	var placed: GridInventory.PlacedItem = _inventory().get_item_at(grid_pos) if _inventory() else null
	if placed and not _drag.is_dragging():
		_start_drag_from_grid(placed, grid_pos)
		_sell()


func _on_stash_item_double_clicked(item: ItemData, index: int) -> void:
	if not _drag.is_dragging():
		_start_drag_from_stash(item, index)
		_sell()


func _on_mouse_released(mouse_pos: Vector2 = get_global_mouse_position()) -> void:
	if _is_over(_counter, mouse_pos) or _is_over(_counter_word, mouse_pos):
		_drop_on_stall()
	else:
		super(mouse_pos)


func _process(delta: float) -> void:
	super(delta)
	_counter.highlight_drop_target(_drag.is_dragging() and not _is_buying() and _is_over(_counter))


func _drop_on_stall() -> void:
	if _is_buying():
		_cancel_drag()
	else:
		_sell()


## Sells the item in hand.
func _sell() -> void:
	var from_backpack: bool = _drag.source == InventoryDragState.Source.GRID
	var price: int = _visit.take_in(_drag.item)
	_end_drag()
	_refresh_stall()
	if from_backpack:
		EventBus.inventory_changed.emit(_current_character_id)
	else:
		EventBus.stash_changed.emit()
	traded.emit(price, get_global_mouse_position())
