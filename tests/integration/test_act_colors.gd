extends GutTest
## The menus take the colour of the act (DesignTokens.set_act).

const MainMenu = preload("res://scenes/main_menu/main_menu.tscn")
const _SettingRow = preload("res://scenes/menus/camp/options/setting_row.gd")
const _Setting = preload("res://scenes/menus/camp/options/game_setting.gd")
const _CampHome = preload("res://scenes/menus/camp/camp_home.gd")
const _RoomPanel = preload("res://scenes/dungeon_world/dungeon_room_panel.gd")
const _DIR := "user://test_saves_act_colors/"
const _LIGHT := 4  ## the act whose brush is bright

var _saves_dir: String


func before_each() -> void:
	_saves_dir = SaveManager.saves_dir
	SaveManager.saves_dir = _DIR
	SaveManager.delete_slot(0)
	SaveManager.delete_slot(1)
	GameManager.new_game()


func after_each() -> void:
	SaveManager.delete_slot(0)
	SaveManager.delete_slot(1)
	if DirAccess.dir_exists_absolute(_DIR + "auto"):
		for file in DirAccess.get_files_at(_DIR + "auto"):
			DirAccess.remove_absolute(_DIR + "auto/" + file)
	SaveManager.saves_dir = _saves_dir
	GameManager.new_game()


func test_a_new_game_has_the_colour_of_the_first_act() -> void:
	GameManager.set_flag(GameManager.ACT_FLAG, 3)
	GameManager.new_game()
	assert_eq(GameManager.get_act(), 1)
	assert_eq(DesignTokens.act_brush, _brush_of(1))


func test_each_act_has_its_own_colours() -> void:
	var seen: Array[Color] = []
	for act in range(1, DesignTokens.ACT_COLORS.size() + 1):
		GameManager.set_flag(GameManager.ACT_FLAG, act)
		assert_does_not_have(seen, DesignTokens.act_brush)
		seen.append(DesignTokens.act_brush)
		var brush: CubeBrush = autofree(CubeBrush.new())
		assert_eq(brush.color, DesignTokens.act_brush)


func test_an_act_without_colours_keeps_the_nearest() -> void:
	DesignTokens.set_act(99)
	assert_eq(DesignTokens.act_brush, _brush_of(DesignTokens.ACT_COLORS.size()))
	DesignTokens.set_act(0)
	assert_eq(DesignTokens.act_brush, _brush_of(1))


func test_a_loaded_game_brings_its_act_back() -> void:
	GameManager.set_flag(GameManager.ACT_FLAG, 2)
	SaveManager.save_to_slot(0)
	GameManager.new_game()
	assert_true(SaveManager.load_from_slot(0))
	assert_eq(GameManager.get_act(), 2)
	assert_eq(DesignTokens.act_brush, _brush_of(2))


func test_the_main_menu_has_the_colours_of_the_last_save() -> void:
	GameManager.set_flag(GameManager.ACT_FLAG, 3)
	SaveManager.save_to_slot(0)
	GameManager.new_game()
	var menu: Control = MainMenu.instantiate()
	add_child_autofree(menu)
	var shader := menu._left_panel.material as ShaderMaterial
	assert_eq(shader.get_shader_parameter("flame"), _brush_of(3))
	assert_eq(menu._home._rows[0].brush.color, _brush_of(3))


func test_the_last_act_is_the_one_of_the_most_recent_save() -> void:
	assert_eq(SaveManager.get_last_act(), 1, "no save")
	GameManager.set_flag(GameManager.ACT_FLAG, 2)
	SaveManager.save_to_slot(0)
	GameManager.set_flag(GameManager.ACT_FLAG, 4)
	SaveManager.save_to_slot(1)
	var meta: Dictionary = SaveManager.get_slot_meta(0)
	meta["entries"][0]["timestamp"] = "2999-01-01T00:00:00"
	SaveManager._write_meta(SaveManager._slot_dir(0), meta)
	assert_eq(SaveManager.get_last_act(), 2)


func test_the_auto_save_counts_among_the_last_saves() -> void:
	SaveManager.save_to_slot(0)
	GameManager.set_flag(GameManager.ACT_FLAG, 3)
	GameManager.add_gold(7)
	var gold: int = GameManager.gold
	SaveManager.auto_save()
	var meta: Dictionary = SaveManager.get_auto_save_meta()
	meta["entries"][0]["timestamp"] = "2999-01-01T00:00:00"
	SaveManager._write_meta(SaveManager._auto_dir(), meta)
	assert_eq(SaveManager.get_last_act(), 3)
	GameManager.new_game()
	assert_true(SaveManager.load_most_recent())
	assert_eq(GameManager.gold, gold)
	meta["entries"][0].erase("act")
	SaveManager._write_meta(SaveManager._auto_dir(), meta)
	assert_eq(SaveManager.get_last_act(), 1, "a save made before the acts")


func test_a_small_choice_stays_on_a_bright_brush() -> void:
	DesignTokens.set_act(_LIGHT)
	var button := BrushButton.new("All")
	add_child_autofree(button)
	assert_lt(button.brush.ragged, 1.0)
	assert_eq(button.get_theme_color("font_pressed_color"), DesignTokens.BONE, "held down, no brush")
	button.light(true)
	assert_eq(button.get_theme_color("font_pressed_color"), DesignTokens.INK)
	assert_eq(button.get_theme_color("font_outline_color"), DesignTokens.act_brush)
	button.light(false)
	assert_eq(button.get_theme_color("font_outline_color"), DesignTokens.INK)


func test_words_are_dark_on_a_bright_brush_and_light_again_after() -> void:
	DesignTokens.set_act(_LIGHT)
	var row := BrushRow.new()
	add_child_autofree(row)
	row.fill("Wolves", "20 gold", 0)
	row.select(true)
	assert_eq(row._heading.get_theme_color("font_color"), DesignTokens.INK)
	assert_eq(row._note.get_theme_color("font_color"), DesignTokens.INK)
	row.select(false)
	assert_eq(row._heading.get_theme_color("font_color"), DesignTokens.BONE)


func test_a_setting_is_dark_with_its_arrows_and_cubes() -> void:
	DesignTokens.set_act(_LIGHT)
	var setting: _Setting = _Setting.new()
	setting.name = "Music"
	setting.values = ["0", "1", "2"] as Array[String]
	setting.is_bar = true
	var row := _SettingRow.new()
	add_child_autofree(row)
	row.setup(setting, 0)
	row.select(true)
	assert_eq(row._value.get_theme_color("font_color"), DesignTokens.INK)
	assert_eq(row._arrows[0].get_theme_color("font_pressed_color"), DesignTokens.INK)
	assert_eq(Color(row._cubes[0].color, 1.0), DesignTokens.INK)
	assert_eq(Color(row._arrows[0].get_theme_color("font_color"), 1.0), DesignTokens.INK)


func test_the_main_pieces_have_dark_letters_on_a_bright_brush() -> void:
	DesignTokens.set_act(_LIGHT)
	var action := BrushAction.new()
	add_child_autofree(action)
	assert_eq(action.get_theme_color("font_color"), DesignTokens.INK)
	var hud := WorldHud.new()
	add_child_autofree(hud)
	assert_eq(hud._key.get_theme_color("font_color"), DesignTokens.INK)
	var room: CanvasLayer = _RoomPanel.new()
	add_child_autofree(room)
	room.show_rest("A quiet corner", 0.3)
	assert_eq(room._title.get_theme_color("font_color"), DesignTokens.INK)
	var home: Control = _CampHome.new()
	add_child_autofree(home)
	home.setup([[0, "Inventory"], [1, "Spells"]], null)
	home.appear([], 0)
	assert_eq(home._rows[0].title.get_theme_color("font_color"), DesignTokens.INK)
	assert_eq(home._rows[1].title.get_theme_color("font_color"), DesignTokens.BONE)


func test_lettering_reads_on_every_brush() -> void:
	var brushes: Array = DesignTokens.HERO_ACCENTS.values()
	brushes.append(DesignTokens.ENEMY)
	for colors in DesignTokens.ACT_COLORS:
		brushes.append(colors[0])
	for brush in brushes:
		assert_gt(_contrast(DesignTokens.on_brush(brush), brush), 3.0, str(brush))


func _brush_of(act: int) -> Color:
	return DesignTokens.ACT_COLORS[act - 1][0]


## Of WCAG: 3 is enough for large letters.
func _contrast(a: Color, b: Color) -> float:
	var lights: Array = [a, b].map(
		func(color: Color) -> float: return color.srgb_to_linear().get_luminance() + 0.05)
	return lights.max() / lights.min()
