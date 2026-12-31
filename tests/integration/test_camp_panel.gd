extends GutTest
## The zones of the camp menus (docs/ui-style.md, "Panels").

const Menu = preload("res://scenes/menus/game_menu.gd")
## Teeth and loose cubes beyond the edge (TEETH, STEP and REACH of camp_panel.gdshader).
const _CUBES := 5 * 24.0 + 330.0


func after_each() -> void:
	get_tree().paused = false


func test_a_panel_begins_shut_and_out_of_the_screen() -> void:
	var panel := CampPanel.new(true)
	add_child_autofree(panel)
	assert_eq(panel.width, CampPanel.SHUT)
	assert_lt(panel.width + CampKit.CURVE + _CUBES, 0.0)
	assert_false(panel.visible)
	panel.width = 700.0
	assert_true(panel.visible)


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
	var menu: CanvasLayer = _open_menu()
	for tab: int in [Menu.HOME, Menu.Tab.QUESTS, Menu.Tab.STATS]:
		await _show_page(menu, tab)
		assert_almost_eq(menu._left_panel.width, menu._get_panels(tab).x, 0.01)
		assert_almost_eq(menu._right_panel.width, menu._get_panels(tab).y, 0.01)
	assert_false(menu._left_panel.visible, "shut on the pages of a hero")


func test_the_texts_lie_on_their_panel_on_a_wider_screen() -> void:
	var menu: CanvasLayer = _open_menu()
	menu._root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for screen: Vector2 in [Vector2(2160, 1215), Vector2(2903, 1215)]:
		menu._root.size = screen
		await _show_page(menu, Menu.Tab.STATS)
		assert_lt(_edge(menu), menu._views[Menu.Tab.STATS].global_position.x)
		await _show_page(menu, Menu.Tab.QUESTS)
		assert_lt(_edge(menu), menu._views[Menu.Tab.QUESTS]._brief.global_position.x)
		await _show_page(menu, Menu.Tab.OPTIONS)
		var options: Control = menu._views[Menu.Tab.OPTIONS]
		for part: Control in [options._saves._brief, options._saves._action, options._saves._erase,
				options._settings._name.get_parent(), options._leave._action]:
			assert_lt(_edge(menu), part.global_position.x)


func test_the_panel_beside_a_hero_follows_the_width_of_the_screen() -> void:
	var menu: CanvasLayer = _open_menu()
	menu._root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	menu._root.size = Vector2(2160, 1215)
	await _show_page(menu, Menu.Tab.STATS)
	menu._root.size = Vector2(2903, 1215)
	await _wait_for_panels()
	assert_almost_eq(_edge(menu), Menu._HERO_PANEL_LEFT, 0.01)


## Top and bottom of the edge of the right panel, from the left of the screen.
func _edge(menu: CanvasLayer) -> float:
	return menu._root.size.x - menu._right_panel.width


func _open_menu() -> CanvasLayer:
	GameManager.new_game()
	for id: String in TutorialManager.TUTORIALS:
		GameManager.set_flag(TutorialManager.FLAG_PREFIX + id)
	var menu: CanvasLayer = load("res://scenes/menus/game_menu.tscn").instantiate()
	add_child_autofree(menu)
	menu.toggle()
	return menu


func _show_page(menu: CanvasLayer, tab: int) -> void:
	if tab != Menu.HOME:
		menu.open_tab(tab)
	await _wait_for_panels()


func _wait_for_panels() -> void:
	get_tree().paused = false  # the test waits too
	await wait_seconds(CampPanel.SLIDE_TIME + 0.1)
