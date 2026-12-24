extends "res://scenes/inventory/counter/counter_panel.gd"
## The inventory page over what was just found (docs/loot-and-economy.md): the
## spoils in place of the stash. They go to the stash on leaving; a right click
## marks the ones to leave there.
## In a dungeon the spoils lie on the ground of the room, which is already what stands
## in place of the stash: one list, and what the party does not take stays there.

## The party goes, with what it keeps already in the stash.
signal departed()

const _ACTION_ROOM := Vector2(430, 78)
const _ACTION_SIZE := 42

var _haul: LootHaul = null
var _action := BrushAction.new(_ACTION_ROOM)
var _held_stays: bool = false  ## the item in hand was marked to be left
var _gone: bool = false


func _ready() -> void:
	super()
	_action.add_theme_font_size_override("font_size", _ACTION_SIZE)
	_action.pressed.connect(depart)
	$RightPanel.add_child(_action)


func open_haul(haul: LootHaul) -> void:
	_haul = haul
	if _is_on_ground():
		haul.lay_down(GameManager.party)
		_counter_word.visible = false
		show_counter(false)
		EventBus.stash_changed.emit()
	_refresh_all()


func _is_on_ground() -> bool:
	return GameManager.party.is_stash_closed


func show_counter(shown: bool) -> void:
	super(shown and not _is_on_ground())


func _get_counter_name() -> String:
	return "Spoils"


func _make_counter() -> Control:
	var pile: PanelContainer = _make_list()
	pile.marks_left = true
	pile.item_clicked.connect(_on_spoil_clicked)
	pile.item_double_clicked.connect(_on_spoil_double_clicked)
	pile.item_use_requested.connect(_on_spoil_refused)
	return pile


func _shown_list() -> PanelContainer:
	return _counter if is_counter_shown() else _stash_panel


func _refresh_all() -> void:
	super()
	_refresh_spoils()


func _on_stash_changed() -> void:
	super()
	_refresh_spoils()


func _refresh_spoils() -> void:
	if _haul == null or _gone:
		return
	if _is_on_ground():
		var lying: int = GameManager.party.get_store().size()
		_action.offer("Leave %d here" % lying if lying > 0 else "Go on", true)
		return
	_counter.refresh(_haul.items, _haul.list_left())
	var over: int = _haul.count_over(GameManager.party)
	var kept: int = _haul.count_kept()
	var word: String = "Leave %d here" % over if over > 0 else "Go on" if kept == 0 else "Take %d and go" % kept
	if word != _action.text:
		_action.offer(word, over == 0)


# ---------------------------------------------------------------------------
# Spoils
# ---------------------------------------------------------------------------

func _on_spoil_clicked(item: ItemData, index: int) -> void:
	if _drag.is_dragging():
		_drop_on_spoils()
		return
	_drag.start_from_counter(item, index, Engine.get_process_frames())
	_held_stays = _haul.take(index)
	_refresh_spoils()
	_show_lifted()


## To its best place in the backpack. Without one it waits for the stash.
func _on_spoil_double_clicked(item: ItemData, index: int) -> void:
	var inv: GridInventory = _inventory()
	if inv == null or _drag.is_dragging():
		return
	var place: Dictionary = ItemPlacer.find_best(inv, item)
	if place.is_empty():
		EventBus.show_message.emit(ItemPlacer.explain_refusal(inv, item))
		AudioManager.play_sfx("error_invalid")
		return
	_on_spoil_clicked(item, index)
	_drag.rotation = place["rotation"]
	_put_down(inv, place["pos"])


## Right click: left there, or taken after all.
func _on_spoil_refused(_item: ItemData, index: int) -> void:
	if _drag.is_dragging():
		return
	_haul.toggle(index)
	_refresh_spoils()
	AudioManager.play_sfx("item_place")


func _on_mouse_released(mouse_pos: Vector2 = get_global_mouse_position()) -> void:
	if _is_over(_counter, mouse_pos) or _is_over(_counter_word, mouse_pos):
		_drop_on_spoils()
	else:
		super(mouse_pos)


func _process(delta: float) -> void:
	super(delta)
	_counter.highlight_drop_target(_drag.is_dragging() and _is_over(_counter))


## An item of the party put on the spoils is one of them until they leave.
func _drop_on_spoils() -> void:
	if _drag.source == InventoryDragState.Source.COUNTER:
		_cancel_drag()
		return
	var from_backpack: bool = _drag.source == InventoryDragState.Source.GRID
	_haul.put(_drag.item)
	_end_drag()
	if from_backpack:
		EventBus.inventory_changed.emit(_current_character_id)
	else:
		EventBus.stash_changed.emit()
	_refresh_spoils()


## Delete: a spoil is only marked to be left, and can still be taken.
func _ask_to_discard_dragged() -> void:
	if _drag.source != InventoryDragState.Source.COUNTER:
		super()
		return
	_held_stays = true
	_cancel_drag()


func _put_back_on_counter() -> void:
	_haul.put(_drag.item, _drag.source_stash_index, _held_stays)
	_refresh_spoils()


# ---------------------------------------------------------------------------
# Leaving
# ---------------------------------------------------------------------------

## Sends what is kept to the stash and goes. A stash too full stops the party:
## the player chooses what stays. Only once: the page stays up while it fades.
func depart() -> void:
	if _gone:
		return
	if _drag.is_dragging():
		_cancel_drag()
	var kept: int = _haul.count_kept()
	var over: int = _haul.count_over(GameManager.party)
	if not _haul.store(GameManager.party):
		show_counter(true)
		EventBus.show_message.emit("The stash is full: right click %d to leave here" % over)
		AudioManager.play_sfx("error_invalid")
		return
	_gone = true
	if kept > 0:
		EventBus.stash_changed.emit()
	departed.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if is_visible_in_tree() and not _drag.is_dragging() and event.is_pressed() \
			and not event.is_echo() and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		depart()
		get_viewport().set_input_as_handled()
