extends BrushRow
## One line of the settings: its name, and what it is set to between two arrows,
## on a row of cubes, or as a key.

## The value was clicked on a key: wait for the new one.
signal key_requested()
## The value changed from this row.
signal changed()

const _Setting := preload("res://scenes/menus/camp/options/game_setting.gd")
const _ROOM := Vector2(710, 50)
const _VALUE_AT := 310.0
const _ARROW_WIDTH := 38.0
const _VALUE_WIDTH := 290.0
const _VALUE_SIZE := 24
const _CUBE := 16.0
const _CUBE_GAP := 6
const _UNUSABLE_ALPHA := 0.35

var setting: _Setting

var _value: Label
var _value_box := Control.new()
var _cubes: Array[ColorRect] = []
var _arrows: Array[BrushButton] = []
var _words_color: Color = DesignTokens.BONE


func _init() -> void:
	super(_ROOM)
	name_room = _VALUE_AT - _NAME_AT - DesignTokens.GAP_S


func setup(shown: _Setting, variant: int) -> void:
	setting = shown
	fill(setting.name, "", variant)
	_value_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_value_box.position.x = _VALUE_AT
	_words.add_child(_value_box)
	_value = CampKit.label("", _VALUE_SIZE)
	_value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_value.size = Vector2(_VALUE_WIDTH, size.y)
	_value_box.add_child(_value)
	if setting.action.is_empty():
		_add_arrow("<", -1, 0.0)
		_add_arrow(">", 1, _ARROW_WIDTH + _VALUE_WIDTH)
	if setting.is_bar:
		_add_cubes()
	else:
		_value.position.x = _ARROW_WIDTH
		_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if setting.action.is_empty() \
			else HORIZONTAL_ALIGNMENT_LEFT
	refresh()


## The value is as wide in every row.
func _measure() -> void:
	_brush.size.x = size.x + _BRUSH_OVERRUN
	_reach = size.x


## Shows the setting as it is now.
func refresh() -> void:
	_value_box.modulate.a = 1.0 if setting.can_change() else _UNUSABLE_ALPHA
	if not setting.action.is_empty():
		_value.text = InputManager.get_action_key_name(setting.action)
		return
	_value.text = setting.values[setting.current]
	_color_cubes()


func _color_words(color: Color) -> void:
	super(color)
	_words_color = color
	_value.add_theme_color_override("font_color", color)
	for arrow in _arrows:
		arrow.add_theme_color_override("font_color", Color(color, DesignTokens.BONE_DIM.a))
		arrow.add_theme_color_override("font_hover_color",
			DesignTokens.act_soft if color == DesignTokens.BONE else color)
		arrow.add_theme_color_override("font_pressed_color", color)
		arrow.add_theme_color_override("font_hover_pressed_color", color)
	_color_cubes()


func _color_cubes() -> void:
	for i in range(_cubes.size()):
		_cubes[i].color = _words_color if i < setting.current else Color(_words_color, 0.2)


## Waiting for the new key.
func ask_key() -> void:
	_value.text = "Press a key"


func change(step: int) -> void:
	if setting.move(step):
		_show_change()


func _show_change() -> void:
	refresh()
	CampKit.pop(_value, 1.12, 0.15)
	AudioManager.play_sfx("button_click")
	changed.emit()


func _add_arrow(word: String, step: int, at: float) -> void:
	var arrow := BrushButton.new(word, 26)
	arrow.toggle_mode = false
	arrow.position.x = at
	arrow.size = Vector2(_ARROW_WIDTH, size.y)
	arrow.pressed.connect(func() -> void:
		pointed.emit()
		change(step))
	_value_box.add_child(arrow)
	_arrows.append(arrow)


## One cube for each step of the bar over the lowest value, then the value.
func _add_cubes() -> void:
	for i in range(setting.values.size() - 1):
		var cube := ColorRect.new()
		cube.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cube.size = Vector2(_CUBE, _CUBE)
		cube.position = Vector2(_ARROW_WIDTH + i * (_CUBE + _CUBE_GAP), (size.y - _CUBE) / 2.0)
		_value_box.add_child(cube)
		_cubes.append(cube)
	var bar_width: float = _cubes.size() * (_CUBE + _CUBE_GAP)
	_value.position.x = _ARROW_WIDTH + bar_width
	_value.size.x = _VALUE_WIDTH - bar_width
	_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	pointed.emit()
	var at: float = click.position.x - _line.position.x - _words.position.x - _VALUE_AT - _ARROW_WIDTH
	if at < 0.0 or at > _VALUE_WIDTH:
		return
	if not setting.action.is_empty():
		key_requested.emit()
	elif setting.is_bar and at < _cubes.size() * (_CUBE + _CUBE_GAP):
		if setting.choose(int(at / (_CUBE + _CUBE_GAP)) + 1):
			_show_change()
