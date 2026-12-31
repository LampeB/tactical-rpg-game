extends Control
## Settings of one section (screen, sound or keys): the lines on the left, what
## the chosen one does on the right. Every change applies at once.

signal message_requested(text: String)

const _Settings := preload("res://scenes/menus/camp/options/game_settings.gd")
const _Setting := preload("res://scenes/menus/camp/options/game_setting.gd")
const _Row := preload("res://scenes/menus/camp/options/setting_row.gd")
const _LIST_WIDTH := 860.0
const _BRUSH_ROOM := 34  ## on the left of the lines, for their brush
const _BRIEF_AT := -530.0  ## from the right
const _BRIEF_WIDTH := 430.0

enum Section { SCREEN, SOUND, KEYS }

var _rows: Array[_Row] = []
var _selected: int = -1
var _section: Section = Section.SCREEN
var _built_for: float = 1.0  ## text size of the lines
var _asking: bool = false  ## the next key pressed goes to the selected line
var _swallowed: Key = KEY_NONE  ## its release must not reach the menu
var _scroll := ScrollContainer.new()
var _list: VBoxContainer = UiKit.vbox(DesignTokens.GAP_XS)
var _name: Label = CampKit.title("", 44)
var _about: Label = CampKit.label("", 25)
var _reset := BrushButton.new("", 24)
var _reset_all := BrushButton.new("Reset every key", 24)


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
	_add_brief()
	visibility_changed.connect(_stop_asking)


func _add_brief() -> void:
	var brief := CurveBox.new()
	brief.add_theme_constant_override("separation", DesignTokens.GAP_M)
	brief.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(brief)
	brief.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	brief.offset_left = _BRIEF_AT
	brief.offset_right = _BRIEF_AT + _BRIEF_WIDTH
	brief.add_child(_name)
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_about.custom_minimum_size.x = _BRIEF_WIDTH
	brief.add_child(_about)
	for button in [_reset, _reset_all]:
		button.toggle_mode = false
		button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		brief.add_child(button)
	_reset.pressed.connect(_reset_key)
	_reset_all.pressed.connect(_reset_every_key)


func show_section(section: Section) -> void:
	_stop_asking()
	_section = section
	_built_for = UIThemes.font_scale
	for row in _rows:
		_list.remove_child(row)
		row.queue_free()
	_rows.clear()
	_selected = -1
	var settings: Array[_Setting] = _Settings.make_keys()
	if section == Section.SCREEN:
		settings = _Settings.make_screen()
	elif section == Section.SOUND:
		settings = _Settings.make_sound()
	for i in range(settings.size()):
		var row := _Row.new()
		row.setup(settings[i], i)
		row.pointed.connect(_select.bind(i))
		row.changed.connect(_refresh_rows)
		row.key_requested.connect(_ask_key)
		_list.add_child(row)
		_rows.append(row)
	_reset_all.visible = section == Section.KEYS
	_scroll.scroll_vertical = 0
	_select(0)


func _rebuild(selected: int) -> void:
	var scroll: int = _scroll.scroll_vertical
	show_section(_section)
	_select(selected)
	_scroll.set_deferred("scroll_vertical", scroll)


func _select(index: int) -> void:
	if index == _selected:
		return
	_stop_asking()
	if _selected >= 0:
		_rows[_selected].select(false)
		AudioManager.play_sfx("button_click")
	_selected = index
	_rows[index].select(true)
	_name.text = _rows[index].setting.name
	_about.text = _rows[index].setting.about
	_refresh_reset()


func _move_selection(step: int) -> void:
	_select(posmod(_selected + step, _rows.size()))
	_scroll.ensure_control_visible(_rows[_selected])


## One setting can open or close another (window mode, resolution), and the size of
## the texts changes the lines themselves.
func _refresh_rows() -> void:
	if UIThemes.font_scale != _built_for:
		_rebuild.call_deferred(_selected)  # the line that changed is still speaking
		return
	for row in _rows:
		row.refresh()


# ---------------------------------------------------------------------------
# Keys
# ---------------------------------------------------------------------------

func _action() -> String:
	return _rows[_selected].setting.action if _selected >= 0 else ""


func _refresh_reset() -> void:
	_reset.visible = not _action().is_empty() and InputManager.custom_bindings.has(_action())
	if _reset.visible:
		_reset.text = "Back to %s" % InputManager.get_default_key_name(_action())


func _ask_key() -> void:
	if _action().is_empty():
		return
	_asking = true
	_rows[_selected].ask_key()


func _stop_asking() -> void:
	if _asking:
		_asking = false
		_rows[_selected].refresh()


## Esc keeps the key as it was.
func _take_key(event: InputEventKey) -> void:
	_swallowed = event.keycode
	if event.keycode != KEY_ESCAPE:
		InputManager.rebind_action(_action(), event)
		AudioManager.play_sfx("item_place")
		var twin: String = _Settings.find_same_key(_action())
		if not twin.is_empty():
			message_requested.emit("This key is also used for: %s" % twin)
	_stop_asking()
	_refresh_reset()


func _reset_key() -> void:
	InputManager.reset_action(_action())
	_stop_asking()
	_refresh_rows()
	_refresh_reset()


func _reset_every_key() -> void:
	InputManager.reset_all_actions()
	_stop_asking()
	_refresh_rows()
	_refresh_reset()
	message_requested.emit("Every key is back to its first choice.")


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or SceneManager.is_transitioning():
		return
	var key: InputEventKey = event as InputEventKey
	if key and not key.pressed:
		if key.keycode == _swallowed and _swallowed != KEY_NONE:
			_swallowed = KEY_NONE
			get_viewport().set_input_as_handled()
		return
	if _asking:
		if key and not key.echo:
			_take_key(key)
		if key:
			get_viewport().set_input_as_handled()
		return
	if _use_key(event):
		get_viewport().set_input_as_handled()


## Arrows only: Q and E change section, and Q is "move left" on AZERTY.
func _use_key(event: InputEvent) -> bool:
	if not event.is_pressed():
		return false
	if event.is_action("ui_down"):
		_move_selection(1)
	elif event.is_action("ui_up"):
		_move_selection(-1)
	elif event.is_action("ui_left"):
		_rows[_selected].change(-1)
	elif event.is_action("ui_right"):
		_rows[_selected].change(1)
	elif event.is_action("ui_accept") and not event.is_echo():
		if _action().is_empty():
			_rows[_selected].change(1)
		else:
			_ask_key()
	else:
		return false
	return true
