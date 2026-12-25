extends Window
## The debug window: gold and a Spatial Rune on the first line, then every item of the game with a
## search and filters, and on the right how many to give and to whom. It is a window
## of its own so that the menu under it gets neither its keys nor its clicks.

const _GOLD_GIFTS: Array[int] = [100, 1000, 10000]
const _COUNTS: Array[int] = [1, 5, 10, 20]
const _TYPES: Array[Array] = [
	["All", -1],
	["Weapons", Enums.ItemType.ACTIVE_TOOL],
	["Gear", Enums.ItemType.PASSIVE_GEAR],
	["Gems", Enums.ItemType.MODIFIER],
	["Items", Enums.ItemType.CONSUMABLE],
	["Materials", Enums.ItemType.MATERIAL],
	["Blueprints", Enums.ItemType.BLUEPRINT],
]
const _STASH := ""  ## destination
const _MARGIN := 90
const _SIDE_WIDTH := 620.0
const _PICTURE_SIZE := Vector2(200, 200)
const _PICTURE_PADDING := 14.0
const _DESCRIPTION_HEIGHT := 150.0
const _TEXT_SIZE := 24
const _HINTS := "Up / Down  choose     Enter or double click  give     Esc or F1  close"


## Buttons of which one is lit.
class Choice:
	extends HFlowContainer
	signal changed()

	var value: Variant
	var _buttons: Dictionary = {}  ## value -> BrushButton

	func _init() -> void:
		add_theme_constant_override("h_separation", DesignTokens.GAP_XXL)

	## `options`: [text, value] pairs. The current value stays when it is one of them.
	func offer(options: Array) -> void:
		for button in get_children():
			remove_child(button)
			button.queue_free()
		_buttons.clear()
		for i in range(options.size()):
			var button := BrushButton.new(options[i][0], _TEXT_SIZE)
			button.pressed.connect(choose.bind(options[i][1]))
			add_child(button)
			_buttons[options[i][1]] = button
		if not _buttons.has(value):
			value = options[0][1]
		_light()

	func choose(to: Variant) -> void:
		value = to
		_light()
		changed.emit()

	func _light() -> void:
		for key in _buttons:
			_buttons[key].light(key == value)


var _items: Array[ItemData] = []  ## the lines of the list
var _gold: Label = CampKit.label("", 30, DesignTokens.FLAME_PALE)
var _rune: BrushButton = null
var _find := LineEdit.new()
var _types := Choice.new()
var _rarities := Choice.new()
var _list := ItemList.new()
var _picture := Control.new()
var _name: Label = CampKit.title("", 40)
var _kind: Label = CampKit.label("", _TEXT_SIZE, DesignTokens.FLAME_PALE)
var _about: Label = CampKit.label("", _TEXT_SIZE, DesignTokens.BONE_DIM)
var _counts := Choice.new()
var _takers := Choice.new()
var _give := BrushAction.new()
var _result: Label = CampKit.label("", _TEXT_SIZE, DesignTokens.FLAME_PALE)


func _init() -> void:
	borderless = true
	transparent_bg = true
	exclusive = true


func _ready() -> void:
	_build()
	EventBus.gold_changed.connect(func(_amount: int) -> void: _refresh_gold())
	get_tree().root.size_changed.connect(_fill_screen)


func open() -> void:
	_fill_screen()
	show()
	_refresh_gold()
	_result.text = ""
	_offer_takers()
	_refresh_list()
	_find.grab_focus()
	_find.select_all()


func _fill_screen() -> void:
	position = Vector2i.ZERO
	size = Vector2i(get_tree().root.get_visible_rect().size)


# ---------------------------------------------------------------------------
# Building
# ---------------------------------------------------------------------------

func _build() -> void:
	var night := ColorRect.new()
	night.color = Color(DesignTokens.INK, 0.94)
	night.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(night)
	var frame := MarginContainer.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		frame.add_theme_constant_override("margin_" + side, _MARGIN)
	add_child(frame)
	var page: VBoxContainer = UiKit.vbox(DesignTokens.GAP_L)
	frame.add_child(page)
	page.add_child(_make_gold_line())
	var columns: HBoxContainer = UiKit.hbox(_MARGIN)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_child(_make_items_column())
	columns.add_child(_make_gift_column())
	page.add_child(columns)
	page.add_child(CampKit.label(_HINTS, 22, DesignTokens.BONE_DIM))


func _make_gold_line() -> HBoxContainer:
	var line: HBoxContainer = UiKit.hbox(DesignTokens.GAP_XL)
	line.add_child(CampKit.title("Debug", 64))
	line.add_child(_gold)
	for amount in _GOLD_GIFTS:
		line.add_child(_make_line_button("+%d" % amount, GameManager.add_gold.bind(amount)))
	line.add_child(_make_line_button("Back to zero",
		func() -> void: GameManager.spend_gold(GameManager.gold)))
	_rune = _make_line_button("+1 Spatial Rune", _give_rune)
	line.add_child(_rune)
	return line


func _make_line_button(text: String, on_pressed: Callable) -> BrushButton:
	var button := BrushButton.new(text, 28)
	button.toggle_mode = false
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(on_pressed)
	return button


func _make_items_column() -> VBoxContainer:
	var column: VBoxContainer = UiKit.vbox(DesignTokens.GAP_M)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_find.placeholder_text = "Find by name or id"
	UIThemes.set_font_size(_find, _TEXT_SIZE)
	_find.text_changed.connect(func(_text: String) -> void: _refresh_list())
	column.add_child(_find)
	_types.offer(_TYPES)
	column.add_child(_types)
	var rarities: Array = [["All", -1]]
	for rarity in Constants.RARITY_NAMES:
		rarities.append([Constants.RARITY_NAMES[rarity], int(rarity)])
	_rarities.offer(rarities)
	column.add_child(_rarities)
	for filter in [_types, _rarities]:
		filter.changed.connect(_refresh_list)
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.focus_mode = Control.FOCUS_NONE  # the search keeps the keys, see _input()
	_list.add_theme_font_override("font", CampKit.READING)
	UIThemes.set_font_size(_list, _TEXT_SIZE)
	_list.item_selected.connect(func(_index: int) -> void: _show_chosen())
	_list.item_activated.connect(func(_index: int) -> void: _give_chosen())
	column.add_child(_list)
	return column


func _make_gift_column() -> VBoxContainer:
	var column: VBoxContainer = UiKit.vbox(DesignTokens.GAP_M)
	column.custom_minimum_size.x = _SIDE_WIDTH
	_picture.custom_minimum_size = _PICTURE_SIZE
	_picture.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_picture.draw.connect(_draw_picture)
	column.add_child(_picture)
	for text in [_name, _kind, _about, _result]:
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_name)
	column.add_child(_kind)
	_about.custom_minimum_size.y = _DESCRIPTION_HEIGHT
	column.add_child(_about)
	column.add_child(CampKit.title("How many", 30, DesignTokens.FLAME_PALE))
	_counts.offer(_COUNTS.map(func(count: int) -> Array: return [str(count), count]))
	column.add_child(_counts)
	column.add_child(CampKit.title("Where", 30, DesignTokens.FLAME_PALE))
	column.add_child(_takers)
	_give.pressed.connect(_give_chosen)
	column.add_child(_give)
	column.add_child(_result)
	return column


# ---------------------------------------------------------------------------
# Choosing
# ---------------------------------------------------------------------------

func _refresh_gold() -> void:
	_gold.text = "%d gold" % GameManager.gold


func _offer_takers() -> void:
	var takers: Array = [["On the ground" if GameManager.party.is_stash_closed else "Stash", _STASH]]
	for id in GameManager.party.roster:
		takers.append([GameManager.party.roster[id].display_name, id])
	_takers.offer(takers)


## The chosen item stays chosen when it is still listed.
func _refresh_list() -> void:
	var chosen: ItemData = _get_chosen()
	_items = DebugGifts.find_items(ItemDatabase.get_all_items(), _find.text.strip_edges(),
		_types.value, _rarities.value)
	_list.clear()
	for item in _items:
		_list.add_item("%s   (%s)" % [item.display_name, Constants.RARITY_NAMES[item.rarity]])
		_list.set_item_custom_fg_color(_list.item_count - 1, ItemArt.edge(item))
	if not _items.is_empty():
		_choose(maxi(_items.find(chosen), 0))
	else:
		_show_chosen()


func _choose(index: int) -> void:
	_list.select(index)
	_list.ensure_current_is_visible()
	_show_chosen()


func _get_chosen() -> ItemData:
	var selected: PackedInt32Array = _list.get_selected_items()
	return null if selected.is_empty() else _items[selected[0]]


func _show_chosen() -> void:
	var item: ItemData = _get_chosen()
	_name.text = item.display_name if item else "Nothing found"
	_kind.text = "%s     %s" % [Constants.RARITY_NAMES[item.rarity], item.id] if item else ""
	_about.text = item.description if item else ""
	_give.offer("Give" if item else "", item != null)
	_picture.queue_redraw()


func _draw_picture() -> void:
	var item: ItemData = _get_chosen()
	if item == null:
		return
	var tile := Rect2(Vector2.ZERO, _PICTURE_SIZE)
	ItemArt.draw_item_tile(_picture, tile, item)
	ItemArt.draw_picture(_picture, item, tile.grow(-_PICTURE_PADDING))


# ---------------------------------------------------------------------------
# Giving
# ---------------------------------------------------------------------------

func _give_chosen() -> void:
	var item: ItemData = _get_chosen()
	if item:
		_give_item(item, _counts.value, _takers.value)


## What the Weaver asks for a bigger bag.
func _give_rune() -> void:
	_give_item(ItemDatabase.get_item(Constants.SPATIAL_RUNE_ITEM_ID), 1, _STASH)


func _give_item(item: ItemData, count: int, taker: String) -> void:
	var party: Party = GameManager.party
	var given: int = DebugGifts.give_item(party, item, count, taker)
	if given > 0:
		_tell_the_game(item, taker)
	AudioManager.play_sfx("item_place" if given > 0 else "error_invalid")
	if given == 0:
		_result.text = "Not given: " + DebugGifts.explain_refusal(party, item, taker)
		return
	if item.is_quest_item:
		_result.text = "%d × %s with the quest items" % [given, item.display_name]
		return
	var place: String = party.tell_store() if taker == _STASH \
		else "in the backpack of " + party.roster[taker].display_name
	_result.text = "%d × %s %s" % [given, item.display_name, place]
	if given < count:
		_result.text += ". No more: " + DebugGifts.explain_refusal(party, item, taker)


func _tell_the_game(item: ItemData, taker: String) -> void:
	if item.is_quest_item:
		EventBus.quest_item_collected.emit(item.id)
		return
	if taker == _STASH:
		EventBus.stash_changed.emit()
	EventBus.inventory_changed.emit(taker)


# ---------------------------------------------------------------------------
# Keys
# ---------------------------------------------------------------------------

## Esc closes when it is released: the menu under the window closes on a release too.
func _input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null:
		return
	match key.keycode:
		KEY_ESCAPE:
			if not key.pressed:
				close_requested.emit()
		KEY_F1:
			if key.pressed and not key.echo:
				close_requested.emit()
		KEY_UP, KEY_DOWN:
			if key.pressed:
				_move(1 if key.keycode == KEY_DOWN else -1)
		KEY_ENTER, KEY_KP_ENTER:
			if key.pressed and not key.echo:
				_give_chosen()
		_:
			return
	set_input_as_handled()


func _move(step: int) -> void:
	if not _items.is_empty():
		_choose(posmod(_list.get_selected_items()[0] + step, _items.size()))
