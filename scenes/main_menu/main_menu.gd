extends Control
## Main menu: the camp of the game, seen from further, with the title over it.

enum Entry { CONTINUE, NEW_GAME, LOAD, SETTINGS, TOOLS, QUIT }

const _CampHome := preload("res://scenes/menus/camp/camp_home.gd")
const _OptionsPage := preload("res://scenes/menus/camp/options/options_page.gd")
const _TITLES := {
	Entry.CONTINUE: "Continue",
	Entry.NEW_GAME: "New game",
	Entry.LOAD: "Load",
	Entry.SETTINGS: "Settings",
	Entry.TOOLS: "Tools",
	Entry.QUIT: "Quit",
}
## Editors, listed under Tools when the settings show them: [name, scene].
const _TOOLS: Array[Array] = [
	["Passive tree", "res://scenes/tree_editor/tree_editor.tscn"],
	["Items", "res://scenes/item_editor/item_editor.tscn"],
	["Villagers", "res://scenes/npc_editor/npc_editor.tscn"],
	["Backpacks", "res://scenes/backpack_editor/backpack_editor.tscn"],
	["Tweaks", "res://scenes/debug/tweaks_editor.tscn"],
	["Sounds", "res://scenes/debug/sound_editor.tscn"],
]
const _SQUAD: Array[String] = ["warrior", "mage", "rogue"]
const _LIST_TOP := 320.0
const _CAMERA_TIME := 0.75
const _BURN_TIME := 0.7
const _READING_MSEC := 500
const _HINTS := "Up / Down  choose     Enter  open"

## Never read: it sets the colours before the pieces below, which take them as they are made.
var _act: int = _wear_last_act()
var _stage := CampStage.new()
var _left_panel := CampPanel.new(true)
var _right_panel := CampPanel.new(false)
var _front := Control.new()  ## title and list
var _home: Control = _CampHome.new()
var _options: Control = _OptionsPage.new()
var _hints: Label = CampKit.hints_line()
var _sparks := EmberSparks.new()
var _toast := CampToast.new()
var _burn := CubeBurn.new()
var _in_tools: bool = false
var _new_game_armed: bool = false  ## chosen once, over existing saves
var _armed_at: int = 0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_add_layer(_stage)
	add_child(_left_panel)
	add_child(_right_panel)
	_add_layer(_front)
	_add_title()
	_home.list_top = _LIST_TOP
	_add_layer(_home, _front)
	_home.chosen.connect(_on_chosen)
	_home.selection_changed.connect(_on_selection_changed)
	_add_options()
	add_child(_hints)
	_add_layer(_sparks)
	add_child(_toast)
	_add_layer(_burn)
	_stage.set_squad(_SQUAD)
	_stage.cut(CampStage.FAR)
	_show_home(Entry.CONTINUE)
	_burn.reveal(_BURN_TIME)
	AudioManager.play_music("main_menu")
	AudioManager.leave_places()


## {"page": "load"}: opens on the saves (defeat in a fight).
func receive_data(data: Dictionary) -> void:
	if data.get("page", "") == "load":
		_open_options(_OptionsPage.Section.LOAD)


## The colours of the act of the last save.
static func _wear_last_act() -> int:
	var act: int = SaveManager.get_last_act()
	DesignTokens.set_act(act)
	return act


func _add_layer(layer: Control, parent: Control = self) -> void:
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _add_title() -> void:
	var above: Label = CampKit.title("Legend of the", 50, DesignTokens.act_pale)
	above.position = Vector2(CampKit.SCREEN_MARGIN + 6.0, 66)
	_front.add_child(above)
	var title: Label = CampKit.title("Valley's End", 132)
	title.position = Vector2(CampKit.SCREEN_MARGIN, 98)
	_front.add_child(title)


func _add_options() -> void:
	var sections: Array[int] = [_OptionsPage.Section.LOAD, _OptionsPage.Section.SCREEN,
		_OptionsPage.Section.SOUND, _OptionsPage.Section.KEYS]
	_options.setup(sections)
	add_child(_options)
	_options.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_options.offset_left = _OptionsPage.SIDE
	_options.offset_top = 104.0
	_options.offset_right = -_OptionsPage.SIDE
	_options.offset_bottom = -76.0
	_options.hints_changed.connect(func(text: String) -> void: _hints.text = text + "     Esc  back")
	_options.message_requested.connect(_toast.say)


# ---------------------------------------------------------------------------
# List and pages
# ---------------------------------------------------------------------------

func _show_home(entry: Entry) -> void:
	_in_tools = false
	_new_game_armed = false
	_front.visible = true
	_options.visible = false
	_hints.text = _HINTS
	_left_panel.slide_to(_CampHome.PANEL)
	_right_panel.slide_to(CampPanel.SHUT)
	var entries: Array = []
	for id in _TITLES:
		if _is_offered(id):
			entries.append([id, _TITLES[id]])
	_home.setup(entries, _stage)
	_home.set_subtitle(Entry.CONTINUE, "From the last save")
	_home.appear([], entry if _is_offered(entry) else Entry.NEW_GAME)
	_stage.go(CampStage.WIDE, _CAMERA_TIME)


func _is_offered(entry: Entry) -> bool:
	match entry:
		Entry.CONTINUE, Entry.LOAD:
			return SaveManager.has_any_save()
		Entry.TOOLS:
			return DisplayManager.debug_mode
	return true


func _show_tools() -> void:
	_in_tools = true
	var entries: Array = []
	for i in range(_TOOLS.size()):
		entries.append([i, _TOOLS[i][0]])
	_home.setup(entries, _stage)
	_home.appear([], 0)
	_hints.text = _HINTS + "     Esc  back"


func _open_options(section: int) -> void:
	_front.visible = false
	_options.visible = true
	_options.open(section)
	_left_panel.slide_to(_OptionsPage.PANELS.x)
	_right_panel.slide_to(_OptionsPage.PANELS.y)
	_stage.go(CampStage.BETWEEN_WIDE, _CAMERA_TIME)


func _on_selection_changed(at: Vector2) -> void:
	if _new_game_armed:
		_new_game_armed = false
		_home.set_subtitle(Entry.NEW_GAME, "")
	_stage.flare(0.45)
	_sparks.spray(at, 10, Vector2(260, -60))


func _on_chosen(entry: int) -> void:
	if SceneManager.is_transitioning():
		return
	AudioManager.play_sfx("item_place")
	_stage.flare()
	if _in_tools:
		SceneManager.push_scene(_TOOLS[entry][1])
		return
	match entry:
		Entry.CONTINUE:
			_continue()
		Entry.NEW_GAME:
			_start_new_game()
		Entry.LOAD:
			_open_options(_OptionsPage.Section.LOAD)
		Entry.SETTINGS:
			_open_options(_OptionsPage.Section.SCREEN)
		Entry.TOOLS:
			_show_tools()
		Entry.QUIT:
			get_tree().quit()


func _continue() -> void:
	if not SaveManager.load_most_recent():
		_toast.say("No save can be read.")
		return
	SaveManager.start_playtime_tracking()
	_enter_hub()


## Over existing saves, the first choice only asks.
func _start_new_game() -> void:
	if SaveManager.has_any_save() and not _new_game_armed:
		_new_game_armed = true
		_armed_at = Time.get_ticks_msec()
		_home.set_subtitle(Entry.NEW_GAME, "Once more to start over. The slots are kept.")
		return
	if _new_game_armed and Time.get_ticks_msec() - _armed_at < _READING_MSEC:
		return  # a double click has not read the question
	GameManager.new_game()
	_enter_hub()


func _enter_hub() -> void:
	SceneManager.clear_stack()
	SceneManager.replace_scene(Towns.get_current().scene_path)


# ---------------------------------------------------------------------------
# Keys
# ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not event.is_pressed() or SceneManager.is_transitioning():
		return
	if event.is_action("ui_cancel"):
		if event.is_echo() or not _go_back():
			return
	elif _options.visible:
		return
	elif event.is_action("move_down") or event.is_action("ui_down"):
		_home.move_selection(1)
	elif event.is_action("move_up") or event.is_action("ui_up"):
		_home.move_selection(-1)
	elif event.is_action("ui_accept") and not event.is_echo():
		_home.confirm()
	else:
		return
	get_viewport().set_input_as_handled()


func _go_back() -> bool:
	if _options.visible:
		_show_home(Entry.LOAD if _options.section == _OptionsPage.Section.LOAD else Entry.SETTINGS)
	elif _in_tools:
		_show_home(Entry.TOOLS)
	else:
		return false
	AudioManager.play_sfx("menu_close")
	return true
