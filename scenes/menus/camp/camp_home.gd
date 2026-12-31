extends Control
## First page of the game menu: the list of pages over the camp, and the names
## of the heroes over their heads.

## The player chose an entry (its key in setup()).
signal chosen(entry: int)
## The cursor or the arrows reached another entry.
signal selection_changed(at: Vector2)

const PANEL := 570.0  ## width of the panel under the list (CampPanel)
const LIST_TOP := 240.0
const _LIST_X := 84.0
const _NAME_ROOM := 450.0  ## the entries end on the curve
const ROW_HEIGHT := 84.0
const _SUBTITLE_ROOM := 33.0
const _TEXT_SIZE := 62
const _TITLE_HEIGHT := 84.0
const _RESTING_SCALE := 0.72
const _SELECTED_SCALE := 1.35
const _RESTING_ALPHA := 0.55
const _SELECTED_SHIFT := 14.0
const _BRUSH_RECT := Rect2(-240, -6, _NAME_ROOM + 325.0, 88)
const _SUBTITLE_AT := Vector2(-30, 90)
const _TAG_BAR := Vector2(120, 5)


## One line of the list.
class Row:
	var entry: int
	var node: Control
	var brush: CubeBrush
	var title: Label
	var subtitle: Label
	var tween: Tween  ## selected or not
	var move: Tween  ## up or down


## Top of the list. Set before setup().
var list_top: float = LIST_TOP

var _rows: Array[Row] = []
var _selected: int = -1
var _tags: Dictionary = {}  ## character id -> Control
var _stage: CampStage


func _enter_tree() -> void:
	get_viewport().size_changed.connect(_follow_curve)


func _exit_tree() -> void:
	get_viewport().size_changed.disconnect(_follow_curve)


func _follow_curve() -> void:
	for i in range(_rows.size()):
		_rows[i].node.position.x = _left_of(i)


## `entries`: [[key, title], ...] in order. Called again, it changes the list.
func setup(entries: Array, stage: CampStage) -> void:
	_stage = stage
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for row in _rows:
		row.node.queue_free()
	_rows.clear()
	_selected = -1
	for i in range(entries.size()):
		_rows.append(_make_row(i, entries[i][0], entries[i][1]))


func set_subtitle(entry: int, text: String) -> void:
	for row in _rows:
		if row.entry == entry:
			row.subtitle.text = text


## Shows the page with its rows sliding in, `entry` selected.
func appear(squad: Array, entry: int) -> void:
	visible = true
	_make_tags(squad)
	for i in range(_rows.size()):
		CampKit.slide_in(_rows[i].node, _left_of(i), 190.0, 0.03 * i)
	_selected = -1
	for i in range(_rows.size()):
		if _rows[i].entry == entry:
			_select(i)


func selected_entry() -> int:
	return _rows[_selected].entry if _selected >= 0 else -1


func move_selection(step: int) -> void:
	_select(posmod(_selected + step, _rows.size()))


func confirm() -> void:
	if _selected >= 0:
		chosen.emit(_rows[_selected].entry)


func _make_row(index: int, entry: int, text: String) -> Row:
	var row := Row.new()
	row.entry = entry
	row.node = Control.new()
	row.node.size = Vector2(_NAME_ROOM + 60.0, ROW_HEIGHT - 6)
	row.node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.node.mouse_entered.connect(_select.bind(index))
	row.node.gui_input.connect(_on_row_input.bind(index))
	row.brush = CubeBrush.new()
	row.brush.variant = index + 3
	row.brush.position = _BRUSH_RECT.position
	row.brush.size = _BRUSH_RECT.size
	row.node.add_child(row.brush)
	# Selected, it grows to the left and stays under the mouse at every text size.
	row.title = CampKit.fitted_title(text,
		Vector2(_NAME_ROOM / _SELECTED_SCALE, _TITLE_HEIGHT), _TEXT_SIZE)
	row.title.custom_minimum_size.x = _NAME_ROOM
	row.title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.title.pivot_offset = Vector2(_NAME_ROOM, _TITLE_HEIGHT / 2.0)
	row.title.scale = Vector2.ONE * _RESTING_SCALE
	row.title.modulate.a = _RESTING_ALPHA
	row.node.add_child(row.title)
	row.subtitle = CampKit.label("", 23)
	row.subtitle.custom_minimum_size.x = _NAME_ROOM
	row.subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.subtitle.position = _SUBTITLE_AT
	row.subtitle.modulate.a = 0.0
	row.node.add_child(row.subtitle)
	add_child(row.node)
	row.node.position = Vector2(_left_of(index), list_top + index * ROW_HEIGHT)
	return row


## The curve does not move with the selection.
func _left_of(index: int) -> float:
	return _LIST_X + CampKit.curve_at(list_top + (index + 0.5) * ROW_HEIGHT, get_viewport_rect().size.y)


func _on_row_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_select(index)
		confirm()


func _select(index: int) -> void:
	if index == _selected:
		return
	var first: bool = _selected == -1
	_selected = index
	for i in range(_rows.size()):
		_show_selected(_rows[i], i == index)
		var top: float = list_top + i * ROW_HEIGHT + (_SUBTITLE_ROOM if i > index else 0.0)
		if _rows[i].move:
			_rows[i].move.kill()
		_rows[i].move = _rows[i].node.create_tween()
		_rows[i].move.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_rows[i].move.tween_property(_rows[i].node, "position:y", top, 0.24)
	if not first:
		AudioManager.play_sfx("button_click")
	selection_changed.emit(Vector2(_left_of(index) + _NAME_ROOM, list_top + (index + 0.5) * ROW_HEIGHT))


func _show_selected(row: Row, on: bool) -> void:
	row.title.add_theme_color_override("font_color",
		DesignTokens.on_brush(row.brush.color) if on else DesignTokens.BONE)
	if on:
		row.brush.paint()
	else:
		row.brush.wipe()
	if row.tween:
		row.tween.kill()
	row.tween = row.node.create_tween()
	var tween: Tween = row.tween.set_parallel().set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_BACK if on else Tween.TRANS_CUBIC)
	tween.tween_property(row.title, "scale",
		Vector2.ONE * (_SELECTED_SCALE if on else _RESTING_SCALE), 0.24)
	tween.tween_property(row.title, "position:x", _SELECTED_SHIFT if on else 0.0, 0.24)
	tween.tween_property(row.title, "modulate:a", 1.0 if on else _RESTING_ALPHA, 0.15)
	tween.tween_property(row.subtitle, "modulate:a", 0.95 if on else 0.0, 0.2 if on else 0.06)


# ---------------------------------------------------------------------------
# Names over the heroes
# ---------------------------------------------------------------------------

func _make_tags(squad: Array) -> void:
	for id in _tags:
		_tags[id].queue_free()
	_tags.clear()
	var party: Party = GameManager.party
	var tree: PassiveTreeData = PassiveTreeDatabase.get_passive_tree()
	for i in range(squad.size()):
		var id: String = squad[i]
		var tag := Control.new()
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var hero_name: Label = CampKit.title(party.roster[id].display_name, 34)
		hero_name.size.x = 220
		hero_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hero_name.position = Vector2(-110, 0)
		tag.add_child(hero_name)
		_add_tag_bar(tag, 47.0, DesignTokens.MOSS,
			float(party.get_current_hp(id)) / maxi(party.get_max_hp(id, tree), 1))
		_add_tag_bar(tag, 55.0, DesignTokens.INDIGO,
			float(party.get_current_mp(id)) / maxi(party.get_max_mp(id, tree), 1))
		tag.modulate.a = 0.0
		add_child(tag)
		tag.create_tween().tween_property(tag, "modulate:a", 1.0, 0.4).set_delay(0.35)
		_tags[id] = tag


func _add_tag_bar(tag: Control, top: float, color: Color, filled: float) -> void:
	for part in [[Color(0, 0, 0, 0.55), 1.0], [color, clampf(filled, 0.0, 1.0)]]:
		var bar := ColorRect.new()
		bar.color = part[0]
		bar.position = Vector2(-_TAG_BAR.x / 2.0, top)
		bar.size = Vector2(_TAG_BAR.x * part[1], _TAG_BAR.y)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.add_child(bar)


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	for id in _tags:
		_tags[id].position = _stage.above_head(id) + Vector2(0, -56)
