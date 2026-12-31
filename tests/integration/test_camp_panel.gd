extends GutTest
## The zones of the camp menus (docs/ui-style.md, "Panels").

const Menu = preload("res://scenes/menus/game_menu.gd")


func test_a_panel_begins_shut_and_out_of_the_screen() -> void:
	var panel := CampPanel.new(true)
	add_child_autofree(panel)
	assert_eq(panel.width, CampPanel.SHUT)
	assert_lt(panel.width + CampKit.CURVE, 0.0)


func test_the_shader_knows_the_side_the_width_and_the_screen() -> void:
	var panel := CampPanel.new(false)
	add_child_autofree(panel)
	panel.width = 700.0
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.size = Vector2(1000, 500)
	var shader := panel.material as ShaderMaterial
	assert_false(shader.get_shader_parameter("from_left"))
	assert_eq(shader.get_shader_parameter("width"), 700.0)
	assert_eq(shader.get_shader_parameter("area"), Vector2(1000, 500))
	assert_eq(shader.get_shader_parameter("curve"), CampKit.CURVE)


func test_the_mouse_goes_through_a_panel() -> void:
	var panel := CampPanel.new()
	assert_eq(panel.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	panel.free()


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
