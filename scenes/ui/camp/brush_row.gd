class_name BrushRow
extends CurveLine
## One line of a camp list: a name, a short note, and a brush stroke under the
## selected one. The names end and the notes begin on an axis, bent by the curve.

signal pointed()
signal confirmed()

const SIZE := Vector2(480, 50)
const NAME_ROOM := 290.0
const _NAME_AT := 24.0
const _NOTE_MARGIN := 60.0
const _BRUSH_OVERRUN := 40.0  ## the end of the stroke is ragged
const _STROKE_CUBE := 9.0  ## of the stroke, smaller in a low line
const _STROKE_CUBES_HIGH := 7.0
const _RESTING_ALPHA := 0.7
const _DIM_ALPHA := 0.4
## Where the names end, with the usual room.
const AXIS := _NAME_AT + NAME_ROOM
const _NOTE_GAP := 22.0  ## across the axis
const _BRUSH_TAIL := 60.0  ## of the stroke after the last word
const _CHOSEN_SCALE := 1.1
const _CHOSEN_SHIFT := 14.0

## Room for the name; the note has the rest. Set before fill().
var name_room: float = NAME_ROOM
## Set before fill().
var note_size: int = 20
## Set before fill().
var name_size: int = 30

## False: the names begin on the left and the notes end on the right. Set before fill().
var on_axis: bool = true

var _heading: Label
var _brush := CubeBrush.new()
var _words := Control.new()
var _note: Label
var _resting_alpha: float = _RESTING_ALPHA
var _tween: Tween = null
var _was_clicked: bool = false


func _init(room: Vector2 = SIZE) -> void:
	super()
	custom_minimum_size = room
	size = room


## `variant` changes the shape of the brush stroke from one row to the next.
func fill(text: String, note: String, variant: int, dim: bool = false) -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_brush.step = minf(_STROKE_CUBE, size.y / _STROKE_CUBES_HIGH)
	_brush.variant = variant
	_brush.position.x = -30
	_brush.size = size + Vector2(_BRUSH_OVERRUN, 0)
	_line.add_child(_brush)
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.add_child(_words)
	_heading = CampKit.fitted_title(text, Vector2(name_room, size.y), name_size)
	_heading.position.x = _NAME_AT
	_words.add_child(_heading)
	_note = CampKit.label(note, note_size)
	_note.size = Vector2(size.x - _NAME_AT - name_room - _NOTE_MARGIN, size.y)
	_note.position.x = _NAME_AT + name_room
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.add_child(_note)
	if on_axis:
		_put_on_axis()
	else:
		_reach = size.x
	if dim:
		_resting_alpha = _DIM_ALPHA
	_words.modulate.a = _resting_alpha


func _put_on_axis() -> void:
	_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_heading.pivot_offset = Vector2(name_room, size.y / 2.0)
	_note.position.x = _NAME_AT + name_room + _NOTE_GAP
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_note.minimum_size_changed.connect(_measure)  # the font comes with the screen
	_measure()


## The stroke and the mouse go as far as the words.
func _measure() -> void:
	var end: float = _NAME_AT + name_room
	if not _note.text.is_empty():
		end = _note.position.x + _note.get_minimum_size().x
	_brush.size.x = end - _brush.position.x + _BRUSH_TAIL
	_reach = end + _CHOSEN_SHIFT


func select(on: bool) -> void:
	_color_words(DesignTokens.on_brush(_brush.color) if on else DesignTokens.BONE)
	if on:
		_brush.paint()
	else:
		_brush.wipe()
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_words, "position:x", _CHOSEN_SHIFT if on else 0.0, 0.2)
	if on_axis:
		_tween.tween_property(_heading, "scale", Vector2.ONE * (_CHOSEN_SCALE if on else 1.0), 0.2)
	_tween.tween_property(_words, "modulate:a", 1.0 if on else _resting_alpha, 0.15)


func _color_words(color: Color) -> void:
	_heading.add_theme_color_override("font_color", color)
	_note.add_theme_color_override("font_color", color)


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	pointed.emit()
	# The first click of the two may have been on the camp, to open the page.
	if click.double_click and _was_clicked:
		confirmed.emit()
	_was_clicked = true
