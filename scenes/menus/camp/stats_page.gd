extends Control
## All stats page of the game menu: every number of the hero, and what the chosen
## one is made of.

const _ROW_WIDTH := 560.0
const _NAME_ROOM := 340.0
## The first line of a group is what the group is about: it is told louder.
const _MAIN_HEIGHT := 86.0
const _MAIN_SIZE := 52
const _MAIN_VALUE_SIZE := 64
const _LINE_HEIGHT := 44.0
const _LINE_SIZE := 31
const _VALUE_SIZE := 30
const _TOTAL_SIZE := 170
const _DIGITS_SHARE := 0.9  ## of the font size, from the first to the last pixel
const _DIGITS_DROP := 0.04  ## of the font size, left empty over the digits
const _BRUSH_ROOM := 34  ## on the left of the lines, for their brush
const _LIST_AT := 50.0
const _DETAIL_AT := 750.0
const _DETAIL_WIDTH := 500.0
const _GROUP_GAP := 14.0

var _lines: Array[HeroSheet.Line] = []
var _rows: Array[BrushRow] = []
var _selected: int = -1
var _scroll := ScrollContainer.new()
var _list: VBoxContainer = UiKit.vbox(0)
var _detail_scroll := ScrollContainer.new()
var _detail := CurveBox.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(CampKit.night_pool(_LIST_AT, _LIST_AT + _ROW_WIDTH + CampKit.CURVE))
	_add_scroll(_scroll, _LIST_AT - _BRUSH_ROOM, _LIST_AT + _ROW_WIDTH + CampKit.CURVE)
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", _BRUSH_ROOM)
	_scroll.add_child(margin)
	margin.add_child(_list)
	_add_scroll(_detail_scroll, _DETAIL_AT, _DETAIL_AT + _DETAIL_WIDTH + CampKit.CURVE + 20.0)
	_detail.add_theme_constant_override("separation", DesignTokens.GAP_S)
	_detail_scroll.add_child(_detail)


func _add_scroll(scroll: ScrollContainer, left: float, right: float) -> void:
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	scroll.offset_left = left
	scroll.offset_right = right


## Shows a hero; the same line stays chosen from one hero to the next.
func setup_embedded(character_id: String) -> void:
	_lines = HeroSheet.make(character_id)
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_rows.clear()
	var chosen: int = maxi(_selected, 0)
	_selected = -1
	for i in range(_lines.size()):
		_add_row(i)
	if not _rows.is_empty():
		_select(chosen)


func _add_row(index: int) -> void:
	var line: HeroSheet.Line = _lines[index]
	if line.starts_group and index > 0:
		var gap := Control.new()
		gap.custom_minimum_size.y = _GROUP_GAP
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_list.add_child(gap)
	var row := BrushRow.new(Vector2(_ROW_WIDTH, _MAIN_HEIGHT if line.starts_group else _LINE_HEIGHT))
	row.name_room = _NAME_ROOM
	row.name_size = _MAIN_SIZE if line.starts_group else _LINE_SIZE
	row.note_size = _MAIN_VALUE_SIZE if line.starts_group else _VALUE_SIZE
	row.fill(line.name, line.value, index)
	row.mouse_filter = Control.MOUSE_FILTER_PASS  # the wheel scrolls the list
	row.pointed.connect(_select.bind(index))
	row.mouse_entered.connect(_select.bind(index))
	_list.add_child(row)
	_rows.append(row)


func _select(index: int) -> void:
	if index == _selected or not is_visible_in_tree():
		return
	if _selected >= 0:
		_rows[_selected].select(false)
		AudioManager.play_sfx("button_click")
	_selected = index
	_rows[index].select(true)
	_show_detail(_lines[index])


func _show_detail(line: HeroSheet.Line) -> void:
	for child in _detail.get_children():
		_detail.remove_child(child)
		child.queue_free()
	_detail_scroll.scroll_vertical = 0
	_detail.add_child(_make_total(line.value))
	_detail.add_child(CampKit.fitted_title(line.name, Vector2(_DETAIL_WIDTH, 66), 54))
	_detail.add_child(_wrapped(line.about, _DETAIL_WIDTH, DesignTokens.FLAME_PALE))
	var gap := Control.new()
	gap.custom_minimum_size.y = DesignTokens.GAP_M
	_detail.add_child(gap)
	if line.sources.is_empty():
		_detail.add_child(CampKit.label("Nothing yet.", 25, DesignTokens.BONE_DIM))
	for source in line.sources:
		_detail.add_child(_make_source(source))


## The total, much larger than its name. The font leaves a lot of room over and under
## its digits: a box of their height holds them.
func _make_total(value: String) -> Control:
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.custom_minimum_size = Vector2(_DETAIL_WIDTH, UIThemes.scaled_font_size(_TOTAL_SIZE) * _DIGITS_SHARE)
	var total: Label = CampKit.label(value, _TOTAL_SIZE, DesignTokens.FLAME_PALE)
	box.add_child(total)
	total.position.y = -UIThemes.scaled_font_size(_TOTAL_SIZE) * _DIGITS_DROP
	return box


func _make_source(source: PackedStringArray) -> Control:
	if source[1].is_empty():
		return _wrapped(source[0], _DETAIL_WIDTH, DesignTokens.BONE)
	var row: HBoxContainer = UiKit.hbox(DesignTokens.GAP_M)
	var from: Label = _wrapped(source[0], 0.0, DesignTokens.BONE_DIM)
	from.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.custom_minimum_size.x = _DETAIL_WIDTH
	row.add_child(from)
	row.add_child(CampKit.label(source[1], 27))
	return row


func _wrapped(text: String, width: float, color: Color) -> Label:
	var label: Label = CampKit.label(text, 25, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = width
	return label


## Arrows only: Q is "move left" on AZERTY and changes hero.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_pressed() or _rows.is_empty() \
			or TutorialManager.is_showing():
		return
	if event.is_action("ui_down"):
		_move_selection(1)
	elif event.is_action("ui_up"):
		_move_selection(-1)
	else:
		return
	get_viewport().set_input_as_handled()


func _move_selection(step: int) -> void:
	_select(posmod(_selected + step, _rows.size()))
	_scroll.ensure_control_visible(_rows[_selected])
