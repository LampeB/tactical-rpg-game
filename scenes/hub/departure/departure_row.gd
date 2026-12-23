extends Control
## One line of the departure table: name, and what it pays or why it waits.

signal pointed()
signal confirmed()

const SIZE := Vector2(590, 64)
const _NAME_AT := 24.0
const _NAME_ROOM := 370.0
const _NAME_SIZE := 38
const _NOTE_SIZE := 22
const _RESTING_ALPHA := 0.7
const _LOCKED_ALPHA := 0.4

var departure: Departures.Departure

var _brush := CubeBrush.new()
var _words := Control.new()
var _resting_alpha: float = _RESTING_ALPHA
var _tween: Tween = null
var _was_clicked: bool = false


func setup(shown: Departures.Departure, variant: int) -> void:
	departure = shown
	custom_minimum_size = SIZE
	size = SIZE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_brush.step = 9.0
	_brush.variant = variant
	_brush.position.x = -30
	_brush.size = Vector2(SIZE.x, SIZE.y)
	add_child(_brush)
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_words)
	var heading: Label = CampKit.fitted_title(departure.title, Vector2(_NAME_ROOM, SIZE.y), _NAME_SIZE)
	heading.position.x = _NAME_AT
	_words.add_child(heading)
	var note: Label = CampKit.label(_get_note(), _NOTE_SIZE)
	note.size = Vector2(SIZE.x - _NAME_AT - _NAME_ROOM - 60.0, SIZE.y)
	note.position.x = _NAME_AT + _NAME_ROOM
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.add_child(note)
	if departure.state == Departures.State.LOCKED:
		_resting_alpha = _LOCKED_ALPHA
	_words.modulate.a = _resting_alpha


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


func _get_note() -> String:
	match departure.state:
		Departures.State.LOCKED:
			return "Locked"
		Departures.State.DONE:
			return "Done"
		Departures.State.ACTIVE:
			var done: int = departure.goals_done.count(true)
			var total: int = departure.goals_done.size()
			return "In progress" if total < 2 else "%d / %d goals" % [done, total]
	return "%d gold" % departure.gold if departure.gold > 0 else ""


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	pointed.emit()
	# The first click of the two may have been on the camp, to open the page.
	if click.double_click and _was_clicked:
		confirmed.emit()
	_was_clicked = true
