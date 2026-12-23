extends CanvasLayer
## Unified game menu — tabs in the title bar, hero cards on the left and the
## current view. The full stats have no tab: the hero summary opens them.
## Persistent ESC-key overlay instantiated once by hub.gd and kept alive.
## Opened/closed via toggle(); never freed until the hub scene exits.

signal closed

enum Tab {
	INVENTORY,
	SKILLS,
	PASSIVES,
	STATS,
	QUESTS,
	GLOSSARY,
	OPTIONS,
}

## Tabs that show the hero cards
const CHARACTER_TABS: Array[int] = [Tab.INVENTORY, Tab.SKILLS, Tab.PASSIVES, Tab.STATS]

## Tab buttons. STATS has none: it opens from the hero summary or its key.
const TAB_NAMES: Dictionary = {
	Tab.INVENTORY: "Inventory",
	Tab.SKILLS: "Skills",
	Tab.PASSIVES: "Passives",
	Tab.QUESTS: "Quests",
	Tab.GLOSSARY: "Glossary",
	Tab.OPTIONS: "Options",
}

## Tab shortcut actions (from project Input Map)
const TAB_ACTIONS: Dictionary = {
	Tab.INVENTORY: "open_inventory",
	Tab.SKILLS: "open_skills",
	Tab.PASSIVES: "open_passives",
	Tab.STATS: "open_stats",
	Tab.QUESTS: "open_quest_log",
	Tab.GLOSSARY: "open_glossary",
	Tab.OPTIONS: "open_options",
}

var _current_tab: int = -1
var _current_character_id: String = ""
var _views: Dictionary = {}  # Tab → Control
var _tab_buttons: Dictionary = {}  # Tab → Button

# UI references
var _frame: Control  # ScreenFrame
var _rail: VBoxContainer  # hero cards, then the summary
var _carousel: VBoxContainer  # character_tabs instance
var _summary: PanelContainer  # hero_summary instance
var _back_to_inventory: Button
var _content_area: Control
var _is_open: bool = false
## True between an Esc press that opened the menu and that key's release.
var _swallow_esc_release: bool = false
var _toast_bg: PanelContainer
var _toast_label: Label
var _toast_timer: Timer

const _CharacterTabsScene := preload("res://scenes/inventory/ui/character_tabs.tscn")
const _ScreenFrameScene := preload("res://scenes/ui/components/screen_frame.tscn")
const _HeroSummaryScene := preload("res://scenes/inventory/ui/hero_summary.tscn")
const TOAST_DURATION_SEC := 3.0
const RAIL_WIDTH := 330
const _HINT_CLOSE: Array = ["Esc", "Back to the game"]
const _HINTS_INVENTORY: Array = [["Drag", "Move an item"], ["Right click", "Rotate it"],
	["Ctrl", "Lock the details"], _HINT_CLOSE]


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS

	if GameManager.party and not GameManager.party.squad.is_empty():
		_current_character_id = GameManager.party.squad[0]

	_build_ui()
	_build_toast()

	# Start hidden — hub instantiates this once and keeps it alive
	_frame.visible = false


func _build_ui() -> void:
	_frame = _ScreenFrameScene.instantiate()
	_frame.overlay = true
	_frame.title = "Party"
	add_child(_frame)
	_build_tab_buttons()

	var columns: HBoxContainer = UiKit.hbox(DesignTokens.GAP_L)
	_frame.body.add_child(columns)

	_rail = UiKit.vbox(DesignTokens.GAP_M)
	_rail.custom_minimum_size = Vector2(RAIL_WIDTH, 0)
	columns.add_child(_rail)
	_carousel = _CharacterTabsScene.instantiate()
	_rail.add_child(_carousel)
	_carousel.character_selected.connect(_select_character)
	_summary = _HeroSummaryScene.instantiate()
	_rail.add_child(_summary)
	_summary.all_stats_requested.connect(open_tab.bind(Tab.STATS))
	_back_to_inventory = Button.new()
	_back_to_inventory.text = "Back to the inventory"
	_back_to_inventory.pressed.connect(open_tab.bind(Tab.INVENTORY))
	_rail.add_child(_back_to_inventory)

	_content_area = Control.new()
	_content_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_area.clip_contents = true
	columns.add_child(_content_area)


func _build_tab_buttons() -> void:
	for tab_id in TAB_NAMES:
		var btn := Button.new()
		btn.text = TAB_NAMES[tab_id]
		btn.toggle_mode = true
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.pressed.connect(open_tab.bind(tab_id))
		var events: Array = InputMap.action_get_events(TAB_ACTIONS[tab_id])
		if not events.is_empty() and events[0] is InputEventKey:
			btn.tooltip_text = "Key: %s" % OS.get_keycode_string(events[0].keycode)
		_frame.header.add_child(btn)
		_tab_buttons[tab_id] = btn


# ---------------------------------------------------------------------------
# Open / Close / Toggle
# ---------------------------------------------------------------------------

func is_open() -> bool:
	return _is_open


func toggle() -> void:
	if _is_open:
		_close()
	else:
		_open()


func _open() -> void:
	_is_open = true
	# The menu is mouse-driven, whichever key opened it (Esc or a tab
	# shortcut); the hub and the dungeon capture the cursor again once closed.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Opened by an Esc press (hub, dungeon): the menu closes on an Esc
	# release, so that same key's release must not close it at once.
	_swallow_esc_release = Input.is_key_pressed(KEY_ESCAPE)
	_frame.visible = true
	get_tree().paused = true
	_refresh_party()
	if _current_tab == -1:
		open_tab(Tab.INVENTORY)
	else:
		_refresh_view(_current_tab)


func show_toast(message: String) -> void:
	_toast_label.text = message
	_toast_bg.visible = true
	_toast_timer.stop()
	_toast_timer.start(TOAST_DURATION_SEC)


func open_tab(tab: int) -> void:
	if tab == Tab.PASSIVES:
		_sync_tab_buttons()  # the click lit "Passives", which is a screen, not a tab
		_close()
		SceneManager.push_scene("res://scenes/passive_tree/passive_tree.tscn")
		return

	if tab == _current_tab:
		_sync_tab_buttons()
		return

	# Hide current view
	if _views.has(_current_tab):
		_views[_current_tab].visible = false

	_current_tab = tab

	_sync_tab_buttons()
	_rail.visible = tab in CHARACTER_TABS
	_summary.visible = tab != Tab.STATS
	_back_to_inventory.visible = tab == Tab.STATS
	_frame.set_hints(_HINTS_INVENTORY if tab == Tab.INVENTORY else [_HINT_CLOSE])

	# Create or show view
	if _views.has(tab):
		_refresh_view(tab)
	else:
		_views[tab] = _create_view(tab)
	_views[tab].visible = true


## The full stats are a page of the inventory: its button stays lit.
func _sync_tab_buttons() -> void:
	var lit: int = Tab.INVENTORY if _current_tab == Tab.STATS else _current_tab
	for tab_id in _tab_buttons:
		_tab_buttons[tab_id].set_pressed_no_signal(tab_id == lit)


## Views are kept: show the current hero in one that comes back on screen.
func _refresh_view(tab: int) -> void:
	if tab in CHARACTER_TABS and _views.has(tab) and _views[tab].has_method("setup_embedded"):
		_views[tab].setup_embedded(_current_character_id)


func _create_view(tab: int) -> Control:
	var view: Control = null
	match tab:
		Tab.INVENTORY:
			view = load("res://scenes/inventory/inventory_panel.tscn").instantiate()
			_content_area.add_child(view)
			view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			view.setup_embedded(_current_character_id)
		Tab.SKILLS:
			view = load("res://scenes/character_skills/character_skills.tscn").instantiate()
			_content_area.add_child(view)
			view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			if view.has_method("setup_embedded"):
				view.setup_embedded(_current_character_id)
		Tab.STATS:
			view = load("res://scenes/character_stats/stats_panel.tscn").instantiate()
			_content_area.add_child(view)
			view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			view.setup_embedded(_current_character_id)
		Tab.QUESTS:
			view = load("res://scenes/menus/quest_log_ui.tscn").instantiate()
			_content_area.add_child(view)
			view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		Tab.GLOSSARY:
			view = _create_glossary_placeholder()
		Tab.OPTIONS:
			view = _create_options_view()
	return view


func _create_glossary_placeholder() -> Control:
	var container := Control.new()
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_content_area.add_child(container)

	var hbox := HBoxContainer.new()
	hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hbox.add_theme_constant_override("separation", 8)
	container.add_child(hbox)

	# Category list
	var cat_list := VBoxContainer.new()
	cat_list.custom_minimum_size = Vector2(160, 0)
	hbox.add_child(cat_list)

	var cat_title := Label.new()
	cat_title.text = "Categories"
	cat_title.theme_type_variation = &"TitleLabel"
	UIThemes.set_font_size(cat_title, 22)
	cat_list.add_child(cat_title)

	for cat in ["Items", "Enemies", "Mechanics", "Lore", "Elements"]:
		var btn := Button.new()
		btn.text = cat
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		cat_list.add_child(btn)

	# Content
	var content := Label.new()
	content.text = "Lorem ipsum dolor sit amet, consectetur adipiscing elit. Sed do eiusmod tempor incididunt ut labore et dolore magna aliqua. Ut enim ad minim veniam, quis nostrud exercitation ullamco laboris nisi ut aliquip ex ea commodo consequat.\n\nDuis aute irure dolor in reprehenderit in voluptate velit esse cillum dolore eu fugiat nulla pariatur. Excepteur sint occaecat cupidatat non proident, sunt in culpa qui officia deserunt mollit anim id est laborum."
	content.autowrap_mode = TextServer.AUTOWRAP_WORD
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.theme_type_variation = &"DimLabel"
	hbox.add_child(content)

	return container


# ---------------------------------------------------------------------------
# Heroes
# ---------------------------------------------------------------------------

## Hero cards and summary, from the party as it is now (HP, squad).
func _refresh_party() -> void:
	if GameManager.party == null or GameManager.party.squad.is_empty():
		return
	if not _current_character_id in GameManager.party.squad:
		_current_character_id = GameManager.party.squad[0]
	_carousel.setup(GameManager.party.squad, GameManager.party.roster)
	_carousel.select(_current_character_id)
	_summary.setup(_current_character_id)


func _select_character(char_id: String) -> void:
	if char_id == _current_character_id:
		return
	_current_character_id = char_id
	_carousel.select(char_id)
	_summary.setup(char_id)
	_refresh_view(_current_tab)


func _create_options_view() -> Control:
	var container := Control.new()
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_content_area.add_child(container)

	var hbox := HBoxContainer.new()
	hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hbox.add_theme_constant_override("separation", 8)
	container.add_child(hbox)

	# Options buttons list (like glossary categories)
	var opt_list := VBoxContainer.new()
	opt_list.custom_minimum_size = Vector2(180, 0)
	opt_list.add_theme_constant_override("separation", 4)
	hbox.add_child(opt_list)

	var opt_title := Label.new()
	opt_title.text = "Options"
	opt_title.theme_type_variation = &"TitleLabel"
	UIThemes.set_font_size(opt_title, 22)
	opt_list.add_child(opt_title)

	var sep := HSeparator.new()
	opt_list.add_child(sep)

	for opt in [["Quick Save", "quick_save"], ["Save to Slot", "save"], ["Load", "load"], ["Settings", "settings"], ["Quit to Menu", "quit"]]:
		var btn := Button.new()
		btn.text = opt[0]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 36)
		btn.pressed.connect(_on_option_pressed.bind(opt[1]))
		opt_list.add_child(btn)

	# Right side placeholder
	var info := Label.new()
	info.text = "Select an option from the list."
	info.autowrap_mode = TextServer.AUTOWRAP_WORD
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.theme_type_variation = &"DimLabel"
	info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hbox.add_child(info)

	return container


func _on_option_pressed(option: String) -> void:
	match option:
		"quick_save":
			if SaveManager.auto_save():
				show_toast("Game saved!")
			else:
				show_toast("Nothing to save.")
		"save":
			_close()
			SceneManager.push_scene("res://scenes/menus/save_load_menu.tscn", {"mode": "save"})
		"load":
			_close()
			SceneManager.push_scene("res://scenes/menus/save_load_menu.tscn", {"mode": "load"})
		"settings":
			_close()
			SceneManager.push_scene("res://scenes/settings/settings_menu.tscn")
		"quit":
			SaveManager.auto_save()
			GameManager.is_game_started = false
			_close()
			SceneManager.clear_stack()
			SceneManager.replace_scene("res://scenes/main_menu/main_menu.tscn")


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _shortcut_input(event: InputEvent) -> void:
	if not event is InputEventKey or event.echo or event.pressed:
		return

	if event.keycode == KEY_ESCAPE:
		if _swallow_esc_release:
			_swallow_esc_release = false
			get_viewport().set_input_as_handled()
			return
		if _is_open:
			_close()
			get_viewport().set_input_as_handled()
		return

	for tab_id in TAB_ACTIONS:
		if event.is_action(TAB_ACTIONS[tab_id]):
			if _is_open and _current_tab == tab_id:
				_close()
			else:
				_open()
				open_tab(tab_id)
			get_viewport().set_input_as_handled()
			return


func _close() -> void:
	_is_open = false
	_frame.visible = false
	get_tree().paused = false
	closed.emit()


# ---------------------------------------------------------------------------
# Toast notification
# ---------------------------------------------------------------------------

func _build_toast() -> void:
	_toast_bg = UiKit.panel(&"PopupBox")
	_toast_bg.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_toast_bg.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast_bg.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toast_bg.offset_top = -16.0
	_toast_bg.offset_bottom = -16.0
	_toast_bg.visible = false
	add_child(_toast_bg)

	_toast_label = UiKit.label("", 20)
	_toast_bg.add_child(_toast_label)

	_toast_timer = Timer.new()
	_toast_timer.one_shot = true
	add_child(_toast_timer)
	_toast_timer.timeout.connect(_on_toast_timeout)


func _on_toast_timeout() -> void:
	_toast_bg.visible = false
