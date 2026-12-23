extends "res://scenes/inventory/inventory_panel.gd"
## The inventory page in front of someone (merchant, smith): the same backpack
## at the same place, and a counter that shares the place of the stash. Two
## words above it choose the one to show; an item held over a word opens it.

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


## Shows the counter, or the stash.
func show_counter(shown: bool) -> void:
	_counter.visible = shown
	_stash_panel.visible = not shown
	_counter_word.light(shown)
	_stash_word.light(not shown)
	_on_filter_changed()


func is_counter_shown() -> bool:
	return _counter.visible


## The Esc that closed the discard dialog is up again.
func forget_dialog_esc() -> void:
	_dialog_esc = false


func _process(delta: float) -> void:
	super(delta)
	if not _drag.is_dragging():
		return
	if _is_over(_stash_word) and is_counter_shown():
		show_counter(false)
	elif _is_over(_counter_word) and not is_counter_shown():
		show_counter(true)


## A drop on the word "Stash" is a drop in the stash.
func _on_mouse_released() -> void:
	if not _is_over(_stash_word):
		super()
		return
	if _drag.source != InventoryDragState.Source.STASH:
		_return_to_stash()
	if _drag.is_dragging():
		_cancel_drag()


func _is_over(control: Control) -> bool:
	return control.is_visible_in_tree() \
		and control.get_global_rect().has_point(get_global_mouse_position())
