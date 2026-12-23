class_name BrushRow
extends Control
## One line of a camp list: a name, a short note, and a brush stroke under the
## selected one.

signal pointed()
signal confirmed()

const SIZE := Vector2(590, 64)
const _NAME_AT := 24.0
const _NOTE_MARGIN := 60.0
const _BRUSH_OVERRUN := 40.0  ## the end of the stroke is ragged
const _RESTING_ALPHA := 0.7
const _DIM_ALPHA := 0.4

## Room for the name; the note has the rest. Set before fill().
var name_room: float = 370.0
## Set before fill().
var note_size: int = 22
## Set before fill().
var name_size: int = 38

var _brush := CubeBrush.new()
var _words := Control.new()
var _note: Label
var _resting_alpha: float = _RESTING_ALPHA
var _tween: Tween = null
var _was_clicked: bool = false


func _init(room: Vector2 = SIZE) -> void:
	custom_minimum_size = room
	size = room


## `variant` changes the shape of the brush stroke from one row to the next.
func fill(text: String, note: String, variant: int, dim: bool = false) -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_brush.step = 9.0
	_brush.variant = variant
	_brush.position.x = -30
	_brush.size = size + Vector2(_BRUSH_OVERRUN, 0)
	add_child(_brush)
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_words)
	var heading: Label = CampKit.fitted_title(text, Vector2(name_room, size.y), name_size)
	heading.position.x = _NAME_AT
	_words.add_child(heading)
	_note = CampKit.label(note, note_size)
	_note.size = Vector2(size.x - _NAME_AT - name_room - _NOTE_MARGIN, size.y)
	_note.position.x = _NAME_AT + name_room
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.add_child(_note)
	if dim:
		_resting_alpha = _DIM_ALPHA
	_words.modulate.a = _resting_alpha


## Colour of the stroke; the flame unless a hero has theirs.
func tint(color: Color) -> void:
	_brush.color = color


func select(on: bool) -> void:
	if on:
		_brush.paint()
	else:
		_brush.wipe()
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_words, "position:x", 18.0 if on else 0.0, 0.2)
	_tween.tween_property(_words, "modulate:a", 1.0 if on else _resting_alpha, 0.15)


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	pointed.emit()
	# The first click of the two may have been on the camp, to open the page.
	if click.double_click and _was_clicked:
		confirmed.emit()
	_was_clicked = true
