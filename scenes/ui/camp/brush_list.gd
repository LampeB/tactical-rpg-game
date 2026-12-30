class_name BrushList
extends Control
## A short list of answers on brush strokes, for the mouse and the keyboard: what to
## do in a room, what to say, where to go after a defeat.

signal chosen(index: int)

const _GAP := DesignTokens.GAP_S
const _READING_MSEC := 200  ## the end of a double click or press is not an answer


## One line. A shut one can be read, not chosen.
class Answer:
	var text: String
	var note: String
	var is_open: bool = true
	var action: String
	var payload: Variant

	func _init(what: String, to_do: String = "", with: Variant = null) -> void:
		text = what
		action = to_do
		payload = with


## Set before offer().
var row_room: Vector2 = BrushRow.SIZE
## Set before offer(); the note has the rest of the line.
var name_room: float = BrushRow.NAME_ROOM
var answers: Array[Answer] = []
var selected: int = -1

var _rows: Array[BrushRow] = []
var _offered_at: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func offer(new_answers: Array[Answer]) -> void:
	clear()
	answers = new_answers
	_offered_at = Time.get_ticks_msec()
	var has_notes: bool = answers.any(func(answer: Answer) -> bool: return not answer.note.is_empty())
	for i in range(answers.size()):
		var row := BrushRow.new(row_room)
		row.name_room = name_room
		row.on_axis = has_notes
		row.fill(answers[i].text, answers[i].note, i, not answers[i].is_open)
		row.position.y = i * (row_room.y + _GAP)
		row.mouse_entered.connect(select.bind(i))
		row.pointed.connect(_choose_with_mouse.bind(i))
		add_child(row)
		CampKit.slide_in(row, 0.0, 160.0, i * 0.04)
		_rows.append(row)
	size = Vector2(row_room.x, get_height())
	if not answers.is_empty():
		select(0)


func clear() -> void:
	for row in _rows:
		remove_child(row)
		row.queue_free()
	_rows.clear()
	answers = []
	selected = -1


func get_height() -> float:
	return maxf(0.0, _rows.size() * (row_room.y + _GAP) - _GAP)


func select(index: int) -> void:
	if index == selected:
		return
	if selected >= 0:
		_rows[selected].select(false)
		AudioManager.play_sfx("button_click")
	selected = index
	_rows[index].select(true)


## Nothing is chosen before the list could be read, nor while the screen goes away.
func choose(index: int = selected) -> void:
	if Time.get_ticks_msec() - _offered_at < _READING_MSEC or SceneManager.is_transitioning():
		return
	if index >= 0 and answers[index].is_open:
		chosen.emit(index)


func _choose_with_mouse(index: int) -> void:
	select(index)
	choose(index)


func _input(event: InputEvent) -> void:
	if _rows.is_empty() or not is_visible_in_tree() or not event.is_pressed():
		return
	if event.is_action("ui_down"):
		select(posmod(selected + 1, _rows.size()))
	elif event.is_action("ui_up"):
		select(posmod(selected - 1, _rows.size()))
	elif event.is_action_pressed("ui_accept"):
		choose()
	else:
		return
	if is_inside_tree():
		get_viewport().set_input_as_handled()
