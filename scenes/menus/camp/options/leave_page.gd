extends Control
## Last section of the options page: the main menu or the desktop.

signal chosen(to_desktop: bool)

const _CHOICES: Array[String] = ["Main menu", "Desktop"]
const _BRIEF_AT := -530.0  ## from the right
const _BRIEF_WIDTH := 430.0

var _rows: Array[BrushRow] = []
var _selected: int = -1
var _action := BrushAction.new(Vector2(420, 92))


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in range(_CHOICES.size()):
		var row := BrushRow.new()
		row.on_axis = false
		row.fill(_CHOICES[i], "", i)
		row.position.y = i * (BrushRow.SIZE.y + DesignTokens.GAP_S)
		row.pointed.connect(_select.bind(i))
		row.confirmed.connect(_act)
		add_child(row)
		_rows.append(row)
	var note: Label = CampKit.label("The game is saved first, as a quick save.", 25)
	note.custom_minimum_size.x = _BRIEF_WIDTH
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var brief := CurveBox.new()
	brief.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brief.add_child(note)
	add_child(brief)
	brief.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	brief.offset_left = _BRIEF_AT
	brief.offset_right = _BRIEF_AT + _BRIEF_WIDTH
	add_child(_action)
	_action.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_action.offset_left = _BRIEF_AT
	_action.offset_right = _BRIEF_AT + _action.custom_minimum_size.x
	_action.offset_top = 70.0
	_action.pressed.connect(_act)
	_select(0)
	_action.offer("Leave", true)


func _select(index: int) -> void:
	if index == _selected:
		return
	if _selected >= 0:
		_rows[_selected].select(false)
		AudioManager.play_sfx("button_click")
	_selected = index
	_rows[index].select(true)


func _act() -> void:
	if SceneManager.is_transitioning():  # a second click while the next scene comes
		return
	chosen.emit(_selected == 1)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_pressed() or SceneManager.is_transitioning():
		return
	if event.is_action("ui_down") or event.is_action("ui_up"):
		_select(1 - _selected)
	elif event.is_action("ui_accept"):
		if not event.is_echo():
			_act()
	else:
		return
	get_viewport().set_input_as_handled()
