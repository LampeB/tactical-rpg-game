extends GutTest
## The texts of the camp menus follow one soft curve that does not move
## (docs/ui-style.md, "Curve").

const _HEIGHT := 1000.0
const _Setting := preload("res://scenes/menus/camp/options/game_setting.gd")
const _SpellRow := preload("res://scenes/menus/camp/spells/spell_row.gd")
const _CampHome := preload("res://scenes/menus/camp/camp_home.gd")
const _SettingRow := preload("res://scenes/menus/camp/options/setting_row.gd")


func before_each() -> void:
	get_tree().paused = false


func after_each() -> void:
	UIThemes.font_scale = 1.0


func _make_row(at: float, note: String = "20 gold") -> BrushRow:
	var row := BrushRow.new()
	row.fill("Wolves", note, 0)
	row.position.y = at
	add_child_autofree(row)
	return row


func test_the_curve_is_deepest_at_the_middle_of_the_screen() -> void:
	assert_eq(CampKit.curve_at(_HEIGHT / 2.0, _HEIGHT), CampKit.CURVE)
	assert_eq(CampKit.curve_at(0.0, _HEIGHT), 0.0)
	assert_eq(CampKit.curve_at(_HEIGHT, _HEIGHT), 0.0)
	assert_almost_eq(CampKit.curve_at(200.0, _HEIGHT), CampKit.curve_at(800.0, _HEIGHT), 0.01)
	assert_eq(CampKit.curve_at(-50.0, _HEIGHT), 0.0, "a line scrolled out of the screen")


func test_a_line_follows_the_curve_where_it_stands() -> void:
	var row: BrushRow = _make_row(60.0)
	var high: float = row._line.position.x
	assert_almost_eq(high, CampKit.curve_of(row), 0.01)
	row.position.y = get_viewport().get_visible_rect().size.y / 2.0
	await wait_frames(2)
	assert_gt(row._line.position.x, high, "scrolled to the middle, it leans further")


## A line at the middle of a screen of its own: nothing of the test runner is over it.
func _put_on_a_screen(row: Control) -> SubViewport:
	var screen := SubViewport.new()
	screen.size = Vector2i(2160, 1215)
	add_child_autofree(screen)
	row.position.y = 600.0
	screen.add_child(row)
	return screen


func _click(screen: SubViewport, at: Vector2) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = at
	click.global_position = at
	screen.push_input(click, true)


func test_the_mouse_reaches_a_line_up_to_the_end_of_its_note() -> void:
	var row := BrushRow.new()
	row.fill("Wolves", "a rather long note at the end", 0)
	var screen: SubViewport = _put_on_a_screen(row)
	await wait_frames(2)  # the font comes with the screen
	watch_signals(row)
	var end: float = row._note.global_position.x + row._note.get_minimum_size().x
	assert_gt(end - 5.0, row.get_global_rect().end.x, "the note goes past the row")
	_click(screen, Vector2(end + 60.0, 630.0))
	assert_signal_not_emitted(row, "pointed", "nothing is drawn there")
	_click(screen, Vector2(end - 5.0, 630.0))
	assert_signal_emitted(row, "pointed")


func test_the_mouse_reaches_a_bent_answer_without_a_note() -> void:
	var row := BrushRow.new()
	row.on_axis = false
	row.fill("Leave", "", 0)
	var screen: SubViewport = _put_on_a_screen(row)
	watch_signals(row)
	_click(screen, Vector2(row._line.global_position.x + BrushRow.SIZE.x - 5.0, 630.0))
	assert_signal_emitted(row, "pointed")


func test_the_mouse_reaches_the_end_of_a_bent_spell() -> void:
	var row := _SpellRow.new()
	row.setup({"title": "Fire Bolt", "cost": "5 MP", "ready": true, "new": false, "tiles": []},
		DesignTokens.FLAME)
	var screen: SubViewport = _put_on_a_screen(row)
	await wait_frames(2)
	watch_signals(row)
	assert_gt(row._line.position.x, 100.0)
	_click(screen, Vector2(row._line.global_position.x + row.size.x - 5.0, 630.0))
	assert_signal_emitted(row, "pointed")


func test_the_mouse_reaches_the_first_letter_of_a_camp_entry_in_large_text() -> void:
	UIThemes.font_scale = 1.4
	var home := _CampHome.new()
	var screen: SubViewport = _put_on_a_screen(home)
	home.position.y = 0.0
	home.setup([[0, "Inventory"], [1, "New game"]], null)
	watch_signals(home)
	for i in range(2):
		home._select(i)
		await wait_seconds(0.35)
		var title: Label = home._rows[i].title
		var width: float = CampKit.TITLE.get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			title.get_theme_font_size("font_size")).x
		_click(screen, title.get_global_transform() * Vector2(title.size.x - width + 3.0, 52.0))
		assert_signal_emitted_with_parameters(home, "chosen", [i], i)


func test_the_curve_follows_the_shape_of_the_screen() -> void:
	var row := BrushRow.new()
	row.fill("Wolves", "", 0)
	var screen: SubViewport = _put_on_a_screen(row)
	screen.size = Vector2i(2160, 1800)
	assert_almost_eq(row._line.position.x, CampKit.curve_of(row), 0.01)
	assert_lt(row._line.position.x, 125.0)


func test_a_line_with_its_own_shape_stays_straight() -> void:
	var row := BrushRow.new()
	row.is_curved = false
	row.fill("Attack", "", 0)
	_put_on_a_screen(row)
	assert_eq(row._line.position.x, 0.0)


func test_a_click_on_a_cube_of_a_bent_setting_chooses_it() -> void:
	var setting := _Setting.new()
	setting.is_bar = true
	setting.values.assign(["0", "1", "2", "3", "4"])
	setting.apply = func(_index: int) -> void: pass
	var row := _SettingRow.new()
	row.setup(setting, 0)
	var screen: SubViewport = _put_on_a_screen(row)
	assert_gt(row._line.position.x, 100.0)
	_click(screen, row._cubes[2].get_global_rect().get_center())
	assert_eq(setting.current, 3)


func test_choosing_a_line_does_not_move_the_curve() -> void:
	var row: BrushRow = _make_row(200.0)
	var before: float = row._line.position.x
	row.select(true)
	await wait_seconds(0.3)
	assert_eq(row._line.position.x, before)


func test_names_end_and_notes_begin_on_the_axis() -> void:
	var row: BrushRow = _make_row(200.0)
	assert_eq(row._heading.position.x + row._heading.size.x, BrushRow.AXIS)
	assert_eq(row._heading.horizontal_alignment, HORIZONTAL_ALIGNMENT_RIGHT)
	assert_gt(row._note.position.x, BrushRow.AXIS)
	assert_eq(row._note.horizontal_alignment, HORIZONTAL_ALIGNMENT_LEFT)


func test_the_stroke_is_as_long_as_the_words() -> void:
	var short: BrushRow = _make_row(200.0, "")
	var long: BrushRow = _make_row(300.0, "to tier 6: 4000 gold, 5 runes")
	assert_lt(short._brush.size.x, long._brush.size.x)


func test_answers_without_a_note_begin_on_the_left() -> void:
	var list := BrushList.new()
	add_child_autofree(list)
	list.offer([BrushList.Answer.new("Pray"), BrushList.Answer.new("Leave")] as Array[BrushList.Answer])
	assert_false(list._rows[0].on_axis)
	var priced := BrushList.Answer.new("Kael")
	priced.note = "200 gold"
	list.offer([priced, BrushList.Answer.new("Never mind")] as Array[BrushList.Answer])
	assert_true(list._rows[0].on_axis)
	assert_true(list._rows[1].on_axis, "one list has one axis")


func test_the_lines_of_a_sheet_follow_the_curve() -> void:
	var box := CurveBox.new()
	box.size.x = 400.0
	for i in range(2):
		var line := Label.new()
		line.text = "Line"
		line.custom_minimum_size.y = 200.0
		box.add_child(line)
	add_child_autofree(box)
	await wait_frames(2)
	for line: Control in box.get_children():
		assert_almost_eq(line.position.x, CampKit.curve_of(line), 0.01)
	assert_gt((box.get_child(1) as Control).position.x, (box.get_child(0) as Control).position.x)
	assert_almost_eq((box.get_child(1) as Control).get_rect().end.x, box.size.x, 0.01)
