extends GutTest
## The zones of the camp menus (docs/ui-style.md, "Panels").

const Menu = preload("res://scenes/menus/game_menu.gd")
const _SCREEN := Vector2(2160, 1215)


func _make_panel(from_left: bool) -> CampPanel:
	var panel := CampPanel.new(from_left)
	add_child_autofree(panel)
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.size = _SCREEN
	return panel


func test_the_edge_follows_the_curve_of_the_texts() -> void:
	for from_left: bool in [true, false]:
		var panel: CampPanel = _make_panel(from_left)
		panel.width = 700.0
		var straight: float = 700.0 if from_left else _SCREEN.x - 700.0
		assert_almost_eq(panel.edge_at(0.0), straight, 0.01)
		assert_almost_eq(panel.edge_at(_SCREEN.y / 2.0), straight + CampKit.CURVE, 9.0)


func test_a_shut_panel_is_out_of_the_screen() -> void:
	assert_lt(_make_panel(true).edge_at(_SCREEN.y / 2.0), 0.0)
	assert_gt(_make_panel(false).edge_at(0.0), _SCREEN.x)


func test_the_mouse_goes_through_a_panel() -> void:
	assert_eq(_make_panel(true).mouse_filter, Control.MOUSE_FILTER_IGNORE)


func test_the_panels_change_with_the_page_of_the_game_menu() -> void:
	GameManager.new_game()
	for id: String in TutorialManager.TUTORIALS:
		GameManager.set_flag(TutorialManager.FLAG_PREFIX + id)
	var menu: CanvasLayer = load("res://scenes/menus/game_menu.tscn").instantiate()
	add_child_autofree(menu)
	menu.toggle()
	for tab: int in [Menu.HOME, Menu.Tab.QUESTS, Menu.Tab.STATS]:
		if tab != Menu.HOME:
			menu.open_tab(tab)
		get_tree().paused = false  # the test waits too
		await wait_seconds(CampPanel.SLIDE_TIME + 0.1)
		assert_almost_eq(menu._left_panel.width, Menu._PANELS[tab].x, 0.01)
		assert_almost_eq(menu._right_panel.width, Menu._PANELS[tab].y, 0.01)
	menu._close()
	get_tree().paused = false
