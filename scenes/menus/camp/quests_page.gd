extends Control
## Quests page of the game menu: what is under way, what can be taken and what is
## done, told with the same lines and brief as the departure table.

const _Row := preload("res://scenes/hub/departure/departure_row.gd")
const _Brief := preload("res://scenes/hub/departure/departure_brief.gd")
const _SECTIONS := {
	Departures.State.ACTIVE: "Under way",
	Departures.State.OPEN: "To take",
	Departures.State.DONE: "Done",
}
const _LIST_WIDTH := 640.0
const _BRUSH_ROOM := 34  ## on the left of the lines, for their brush
const _BRIEF_AT := -645.0  ## from the right
const _BRIEF_WIDTH := 510.0
const _ACTION_HEIGHT := 92.0

var _rows: Array[Control] = []
var _selected: int = -1
var _scroll := ScrollContainer.new()
var _list: VBoxContainer = UiKit.vbox(DesignTokens.GAP_S)
var _brief: VBoxContainer = _Brief.new()
var _action := BrushAction.new(Vector2(420, _ACTION_HEIGHT))


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_scroll.offset_left = -_BRUSH_ROOM
	_scroll.offset_right = _LIST_WIDTH + CampKit.CURVE
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", _BRUSH_ROOM)
	_scroll.add_child(margin)
	margin.add_child(_list)
	_brief.width = _BRIEF_WIDTH
	add_child(_brief)
	_brief.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_brief.offset_left = _BRIEF_AT
	_brief.offset_right = _BRIEF_AT + _BRIEF_WIDTH
	add_child(_action)
	_action.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_action.offset_left = _BRIEF_AT + CampKit.CURVE / 2.0
	_action.offset_right = _action.offset_left + _action.custom_minimum_size.x
	_action.offset_top = -_ACTION_HEIGHT
	_action.pressed.connect(_act)
	resized.connect(func() -> void: _brief.room = size.y - _ACTION_HEIGHT - DesignTokens.GAP_L)
	visibility_changed.connect(_on_visibility_changed)
	refresh()


## Lists the quests as they are now, `quest_id` selected, else the first one.
func refresh(quest_id: String = "") -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_rows.clear()
	_selected = -1
	var quests: Array[Departures.Departure] = Departures.list_group(Departures.Group.STORY)
	quests.append_array(Departures.list_group(Departures.Group.CONTRACTS))
	for state in _SECTIONS:
		_add_section(quests.filter(
			func(quest: Departures.Departure) -> bool: return quest.state == state), state)
	var first: int = 0
	for i in range(_rows.size()):
		if _rows[i].departure.id == quest_id:
			first = i
	_select(first)


func _add_section(quests: Array, state: Departures.State) -> void:
	if quests.is_empty():
		return
	_list.add_child(CampKit.list_heading(_SECTIONS[state], BrushRow.AXIS))
	for i in range(quests.size()):
		var row: Control = _Row.new()
		row.setup(quests[i], _rows.size())
		row.pointed.connect(_select.bind(_rows.size()))
		row.confirmed.connect(_act)
		_list.add_child(row)
		_rows.append(row)


func _select(index: int) -> void:
	if index == _selected or index >= _rows.size():
		return
	if _selected >= 0:
		_rows[_selected].select(false)
		AudioManager.play_sfx("button_click")
	_selected = index
	_rows[index].select(true)
	_brief.show_departure(_rows[index].departure)
	_action.offer(_get_action(_rows[index].departure), true)


## What can be done from here; the places are left for from the departure table.
func _get_action(quest: Departures.Departure) -> String:
	if quest.state == Departures.State.OPEN:
		return "Accept"
	if quest.quest.turn_in_npc_id.is_empty() and QuestManager.is_quest_ready_to_complete(quest.id):
		return "Take the reward"
	return ""


func _act() -> void:
	if _selected < 0:
		return
	var quest: Departures.Departure = _rows[_selected].departure
	if _get_action(quest).is_empty():
		return
	if quest.state == Departures.State.OPEN:
		QuestManager.accept_quest(quest.id)
		AudioManager.play_sfx("item_place")
	else:
		QuestManager.complete_quest(quest.id)
	refresh(quest.id)


func _move_selection(step: int) -> void:
	if _rows.is_empty():
		return
	_select(posmod(_selected + step, _rows.size()))
	if _selected == 0:
		_scroll.scroll_vertical = 0  # with the heading over it
	else:
		_scroll.ensure_control_visible(_rows[_selected])


func _on_visibility_changed() -> void:
	if is_visible_in_tree():
		refresh(_rows[_selected].departure.id if _selected >= 0 else "")


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_pressed() or TutorialManager.is_showing():
		return
	if event.is_action("move_down") or event.is_action("ui_down"):
		_move_selection(1)
	elif event.is_action("move_up") or event.is_action("ui_up"):
		_move_selection(-1)
	elif event.is_action("ui_accept"):
		if not event.is_echo():
			_act()
	else:
		return
	get_viewport().set_input_as_handled()
