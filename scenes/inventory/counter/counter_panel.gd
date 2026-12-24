extends "res://scenes/inventory/inventory_panel.gd"
## The inventory page at a counter (merchant, smith, spoils): the same backpack
## at the same place, and a counter that shares the place of the stash. Two
## words above it choose the one to show; an item held over a word opens it.

const _StashPanelScene := preload("res://scenes/inventory/ui/stash_panel.tscn")
const _WORD_SIZE := 34
## Room of the lists, against 1.1 for what is told of the item.
const _LIST_SHARE := 1.5

var _counter: Control
var _counter_word: BrushButton
var _stash_word := BrushButton.new("Stash", _WORD_SIZE)


func _ready() -> void:
	super()
	_counter = _make_counter()
	_counter.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_counter.size_flags_stretch_ratio = _LIST_SHARE
	_stash_panel.size_flags_stretch_ratio = _LIST_SHARE
	$RightPanel.add_child(_counter)
	_counter_word = BrushButton.new(_get_counter_name(), _WORD_SIZE)
	var words: HBoxContainer = UiKit.hbox(DesignTokens.GAP_L)
	words.add_child(_counter_word)
	words.add_child(_stash_word)
	$RightPanel.add_child(words)
	$RightPanel.move_child(words, _stash_panel.get_index())
	_counter_word.pressed.connect(show_counter.bind(true))
	_stash_word.pressed.connect(show_counter.bind(false))
	_stash_panel.hide_title()
	show_counter(true)


## What stands in place of the stash.
func _make_counter() -> Control:
	return Control.new()


func _get_counter_name() -> String:
	return ""


## A list like the stash, for what lies on the counter.
func _make_list() -> PanelContainer:
	var list: PanelContainer = _StashPanelScene.instantiate()
	list.bare = true
	list.set_label_prefix(_get_counter_name(), false)
	list.item_hovered.connect(_on_stash_item_hovered)
	list.item_exited.connect(_on_hover_exited)
	list.filter_changed.connect(_on_filter_changed)
	list.ready.connect(list.hide_title)
	return list


## Shows the counter, or the stash. What a hero's slot listed ends with the list.
func show_counter(shown: bool) -> void:
	var before: PanelContainer = _shown_list()
	if shown != _counter.visible and before.visible and before.is_showing_fitting():
		before.show_fitting([])
	_counter.visible = shown
	_stash_panel.visible = not shown
	_counter_word.light(shown)
	_stash_word.light(not shown)
	_on_filter_changed()


func _name_store() -> void:
	super()
	if GameManager.party:
		_stash_word.text = _get_store_name()


## For the key hints.
func get_store_word() -> String:
	return _get_store_name().to_lower()


func is_counter_shown() -> bool:
	return _counter.visible


## The Esc that closed the discard dialog is up again.
func forget_dialog_esc() -> void:
	_dialog_esc = false


func _process(delta: float) -> void:
	super(delta)
	if _drag.is_dragging():
		_open_list_at(get_global_mouse_position())


## An item held over a word opens its list.
func _open_list_at(at: Vector2) -> void:
	if _is_over(_stash_word, at) and is_counter_shown():
		show_counter(false)
	elif _is_over(_counter_word, at) and not is_counter_shown():
		show_counter(true)


## A drop on the word "Stash" is a drop in the stash.
func _on_mouse_released(mouse_pos: Vector2 = get_global_mouse_position()) -> void:
	if not _is_over(_stash_word, mouse_pos):
		super(mouse_pos)
		return
	if _drag.source != InventoryDragState.Source.STASH:
		_return_to_stash()
	if _drag.is_dragging():
		_cancel_drag()
