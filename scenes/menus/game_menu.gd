extends CanvasLayer
## The game menu (docs/scene-management-and-ui.md): the party's camp at night,
## a list of pages over it, and a page for each. hub.gd and dungeon_world.gd
## each keep one instance alive and open it with toggle().

signal closed

enum Tab {
	INVENTORY,
	SPELLS,
	PASSIVES,
	STATS,
	QUESTS,
	GLOSSARY,
	OPTIONS,
}

## Pages about one hero, chosen with Q and E (by position: A and E on AZERTY).
const CHARACTER_TABS: Array[int] = [Tab.INVENTORY, Tab.SPELLS, Tab.STATS]

## Entries of the camp, in order. STATS has none: it opens from the hero's
## stats or its key.
const _ENTRIES: Array[Array] = [
	[Tab.INVENTORY, "Inventory"],
	[Tab.SPELLS, "Spells"],
	[Tab.PASSIVES, "Passives"],
	[Tab.QUESTS, "Quests"],
	[Tab.GLOSSARY, "Glossary"],
	[Tab.OPTIONS, "Options"],
]

## Shortcut actions (project Input Map)
const TAB_ACTIONS: Dictionary = {
	Tab.INVENTORY: "open_inventory",
	Tab.SPELLS: "open_skills",
	Tab.PASSIVES: "open_passives",
	Tab.STATS: "open_stats",
	Tab.QUESTS: "open_quest_log",
	Tab.GLOSSARY: "open_glossary",
	Tab.OPTIONS: "open_options",
}
## The camp itself, when no page is open.
const HOME := -1

const _HeroTabs := preload("res://scenes/menus/camp/hero_tabs.gd")
const _HeroPlate := preload("res://scenes/menus/camp/hero_plate.gd")
const _SpellsPage := preload("res://scenes/menus/camp/spells/spells_page.gd")
const _CampHome := preload("res://scenes/menus/camp/camp_home.gd")
const TOAST_DURATION_SEC := 3.0
const _PAGE_MARGIN := 74.0
## Room left on the sides of a page: beside the hero, or around the fire.
const _HERO_PAGE_LEFT := 660.0
const _WIDE_PAGE_SIDE := 250.0
const _CAMERA_TIME := 0.75
const _BURN_TIME := 0.7
const _FIRE_AT := Vector2(0.6, 0.62)
const _HINT_BACK := "Esc  back to the fire"
const _HINTS := {
	HOME: "Esc  back to the game",
	Tab.INVENTORY: "Drag  move (R  turn, Delete  discard)     Double click  best place     " \
		+ "Right click  use     F  find     Tab  spells     " + _HINT_BACK,
	Tab.SPELLS: "Up / Down  choose     F  show in the backpack     Tab  inventory     " + _HINT_BACK,
	Tab.STATS: "Esc  back to the inventory",
}

## Set by a scene where the menu must sometimes stay shut (a fight): returns
## false to refuse the shortcuts.
var can_open := Callable()

var _current_tab: int = HOME
var _current_character_id: String = ""
var _views: Dictionary = {}  # Tab -> Control
var _is_open: bool = false
## True between an Esc press that did something else and that key's release.
var _swallow_esc_release: bool = false
## Whether the world behind was drawn before the menu hid it.
var _world_was_hidden: bool = false

var _root: Control
var _stage: CampStage = null  ## built the first time the menu opens
var _shade_left: TextureRect
var _shade_right: TextureRect
var _shade_tween: Tween = null
var _home: Control  # camp_home.gd
var _page: Control  ## everything a page shows
var _hero_tabs: HBoxContainer  # hero_tabs.gd
var _plate: Control  # hero_plate.gd
var _page_title: Label
var _content_area: Control
var _hints: Label
var _gold: Label
var _sparks: EmberSparks
var _burn: CubeBurn
var _banner: SpellBanner
var _toast_bg: PanelContainer
var _toast_label: Label
var _toast_timer: Timer


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	if GameManager.party and not GameManager.party.squad.is_empty():
		_current_character_id = GameManager.party.squad[0]
	_build_ui()
	_build_toast()
	_root.visible = false
	EventBus.show_message.connect(_on_message)
	EventBus.spells_discovered.connect(_on_spells_discovered)
	EventBus.gold_changed.connect(func(_amount: int) -> void: _refresh_gold())


func _exit_tree() -> void:
	if _is_open:
		_show_world(true)


# ---------------------------------------------------------------------------
# Building
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	_root = _full_rect(Control.new())
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_shade_left = _make_shade(true)
	_shade_right = _make_shade(false)
	_home = _full_rect(_CampHome.new())
	_root.add_child(_home)
	_home.chosen.connect(_on_entry_chosen)
	_home.selection_changed.connect(_on_home_selection_changed)
	_build_page()
	_hints = CampKit.label("", 22, DesignTokens.BONE_DIM)
	_hints.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_hints.offset_left = _PAGE_MARGIN
	_hints.offset_top = -50.0
	_root.add_child(_hints)
	_gold = CampKit.label("", 28, DesignTokens.FLAME_PALE)
	_gold.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_gold.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_gold.offset_right = -40.0
	_gold.offset_top = -54.0
	_root.add_child(_gold)
	_sparks = _full_rect(EmberSparks.new())
	_root.add_child(_sparks)
	_banner = SpellBanner.new()
	_root.add_child(_banner)
	_burn = _full_rect(CubeBurn.new())
	_root.add_child(_burn)


func _build_page() -> void:
	_page = _full_rect(Control.new())
	_root.add_child(_page)
	_plate = _HeroPlate.new()
	_page.add_child(_plate)
	_plate.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_plate.offset_left = _PAGE_MARGIN
	_plate.offset_top = -366.0
	_plate.all_stats_requested.connect(open_tab.bind(Tab.STATS))
	_hero_tabs = _HeroTabs.new()
	_hero_tabs.position = Vector2(_PAGE_MARGIN, 46)
	_page.add_child(_hero_tabs)
	_hero_tabs.hero_selected.connect(_select_character)
	_page_title = CampKit.title("", 64)
	_page_title.position.y = 28
	_page.add_child(_page_title)
	_content_area = _full_rect(Control.new())
	_page.add_child(_content_area)


func _full_rect(control: Control) -> Control:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return control


## Night coming from one side of the screen, so that the text on it reads well.
func _make_shade(from_left: bool) -> TextureRect:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	ramp.colors = PackedColorArray([Color(DesignTokens.INK, 0.9), Color(DesignTokens.INK, 0.75),
		Color(DesignTokens.INK, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = ramp
	texture.fill_from = Vector2(0.0 if from_left else 1.0, 0.0)
	texture.fill_to = Vector2(1.0 if from_left else 0.0, 0.0)
	var shade := TextureRect.new()
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_full_rect(shade)
	shade.anchor_left = 0.0 if from_left else 0.28
	shade.anchor_right = 0.55 if from_left else 1.0
	_root.add_child(shade)
	return shade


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


## Opens on the camp.
func _open() -> void:
	_show_menu()
	_show_home()


func _show_menu() -> void:
	if not _is_open:
		_is_open = true
		# The menu is mouse-driven, whichever key opened it (Esc or a page
		# shortcut); the hub and the dungeon capture the cursor again once closed.
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		# Opened by an Esc press (hub, dungeon): the menu closes on an Esc
		# release, so that same key's release must not close it at once.
		_swallow_esc_release = Input.is_key_pressed(KEY_ESCAPE)
		_root.visible = true
		get_tree().paused = true
		_show_world(false)
		_build_stage()
		_stage.process_mode = Node.PROCESS_MODE_INHERIT
		_stage.cut(CampStage.FAR)
		_stage.flare()
		_burn.reveal(_BURN_TIME, _FIRE_AT)
		AudioManager.play_sfx("menu_open")
	_refresh_gold()
	_refresh_party()


func _build_stage() -> void:
	if _stage:
		return
	_stage = CampStage.new()
	_root.add_child(_stage)
	_root.move_child(_stage, 0)
	_full_rect(_stage)
	_home.setup(_ENTRIES, _stage)


## The world behind is covered by the camp: it is not drawn meanwhile.
func _show_world(shown: bool) -> void:
	var viewport: Viewport = get_viewport()
	if shown:
		viewport.disable_3d = _world_was_hidden
	else:
		_world_was_hidden = viewport.disable_3d
		viewport.disable_3d = true


func _close() -> void:
	if not _is_open:
		return
	_is_open = false
	_hide_view(_current_tab)
	_current_tab = HOME
	_banner.clear()
	_root.visible = false
	_stage.process_mode = Node.PROCESS_MODE_DISABLED
	_show_world(true)
	get_tree().paused = false
	AudioManager.play_sfx("menu_close")
	closed.emit()


func _on_message(message: String) -> void:
	if _is_open:
		show_toast(message)


func show_toast(message: String) -> void:
	_toast_label.text = message
	_toast_bg.visible = true
	_toast_timer.stop()
	_toast_timer.start(TOAST_DURATION_SEC)


# ---------------------------------------------------------------------------
# Camp and pages
# ---------------------------------------------------------------------------

func _show_home() -> void:
	var from: int = _current_tab if _current_tab != HOME else Tab.INVENTORY
	_hide_view(_current_tab)
	_current_tab = HOME
	_page.visible = false
	_hints.text = _HINTS[HOME]
	_shade(1.0, 0.0)
	_refresh_subtitles()
	_home.appear(GameManager.party.squad, Tab.INVENTORY if from == Tab.STATS else from)
	_stage.go(CampStage.WIDE, 1.2)


func _on_entry_chosen(entry: int) -> void:
	AudioManager.play_sfx("item_place")
	_stage.flare()
	_sparks.spray(Vector2(420, 260 + 104 * _entry_index(entry)), 46, Vector2(700, -180))
	open_tab(entry)


func _on_home_selection_changed(at: Vector2) -> void:
	_stage.flare(0.45)
	_sparks.spray(at, 10, Vector2(260, -60))


func _entry_index(entry: int) -> int:
	for i in range(_ENTRIES.size()):
		if _ENTRIES[i][0] == entry:
			return i
	return 0


## `entrance`: the backpack comes in with its animation.
func open_tab(tab: int, entrance: bool = true) -> void:
	if tab == Tab.PASSIVES:
		_close()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # the closed menu let the scene hold it
		SceneManager.push_scene("res://scenes/passive_tree/passive_tree.tscn",
			{"character_id": _current_character_id})
		return
	_show_menu()
	if tab == _current_tab:
		return
	var hero_was_shown: bool = _current_tab in CHARACTER_TABS
	_hide_view(_current_tab)
	_current_tab = tab
	_home.visible = false
	_page.visible = true
	_lay_out_page(tab)
	if not _views.has(tab):
		_views[tab] = _create_view(tab)
	_refresh_view(tab)
	_views[tab].visible = true
	_page.modulate.a = 0.0
	create_tween().tween_property(_page, "modulate:a", 1.0, 0.25)
	if tab in CHARACTER_TABS and not hero_was_shown:
		_present_hero(true)
	elif tab not in CHARACTER_TABS:
		_stage.go(CampStage.FAR, _CAMERA_TIME)
	if tab == Tab.INVENTORY:
		if entrance:
			_views[tab].play_entrance()
		TutorialManager.show_tutorial("first_inventory")


func _hide_view(tab: int) -> void:
	if _views.has(tab):
		_views[tab].visible = false


func _lay_out_page(tab: int) -> void:
	var hero_page: bool = tab in CHARACTER_TABS
	_hero_tabs.visible = hero_page
	_plate.visible = hero_page
	_hints.text = _HINTS.get(tab, _HINT_BACK)
	_page_title.text = "" if tab == Tab.INVENTORY else "All stats" if tab == Tab.STATS \
		else str(_ENTRIES[_entry_index(tab)][1])
	var left: float = _HERO_PAGE_LEFT if hero_page else _WIDE_PAGE_SIDE
	_page_title.position.x = left
	_shade(0.45 if hero_page else 1.0, 0.8 if tab == Tab.INVENTORY else 1.0)
	if tab == Tab.INVENTORY:  # lays itself out on the whole screen
		_content_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return
	_content_area.offset_left = left
	_content_area.offset_top = 124.0
	_content_area.offset_right = -40.0 if hero_page else -_WIDE_PAGE_SIDE
	_content_area.offset_bottom = -76.0


func _shade(left: float, right: float) -> void:
	if _shade_tween:
		_shade_tween.kill()
	_shade_tween = create_tween()
	var tween: Tween = _shade_tween.set_parallel()
	tween.tween_property(_shade_left, "modulate:a", left, 0.4)
	tween.tween_property(_shade_right, "modulate:a", right, 0.4)


## Shows the current hero in a view that comes back on screen.
func _refresh_view(tab: int) -> void:
	if tab in CHARACTER_TABS and _views.has(tab):
		_views[tab].setup_embedded(_current_character_id)


func _create_view(tab: int) -> Control:
	match tab:
		Tab.INVENTORY:
			var panel: Control = _add_view("res://scenes/inventory/inventory_panel.tscn")
			panel.stats_previewed.connect(_plate.show_preview)
			panel.preview_ended.connect(_plate.clear_preview)
			panel.item_landed.connect(_on_item_landed)
			return panel
		Tab.SPELLS:
			var spells: Control = _place_view(_SpellsPage.new())
			spells.item_requested.connect(_on_item_requested)
			return spells
		Tab.STATS:
			return _add_view("res://scenes/character_stats/stats_panel.tscn")
		Tab.QUESTS:
			return _add_view("res://scenes/menus/quest_log_ui.tscn")
		Tab.GLOSSARY:
			return _create_glossary_placeholder()
	return _create_options_view()


func _add_view(path: String) -> Control:
	return _place_view(load(path).instantiate())


func _place_view(view: Control) -> Control:
	_content_area.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return view


func _create_glossary_placeholder() -> Control:
	var note: Label = CampKit.label("Nothing is written here yet.", 30, DesignTokens.BONE_DIM)
	_content_area.add_child(note)
	return note


# ---------------------------------------------------------------------------
# Heroes
# ---------------------------------------------------------------------------

## Heroes at the camp and on the open page, from the party as it is now.
func _refresh_party() -> void:
	if GameManager.party == null or GameManager.party.squad.is_empty():
		return
	if not _current_character_id in GameManager.party.squad:
		_current_character_id = GameManager.party.squad[0]
	_stage.set_squad(GameManager.party.squad)
	_hero_tabs.setup(GameManager.party.squad, GameManager.party.roster)
	_hero_tabs.select(_current_character_id)
	_plate.setup(_current_character_id)


func _select_character(char_id: String) -> void:
	if char_id == _current_character_id:
		return
	_current_character_id = char_id
	_hero_tabs.select(char_id)
	_refresh_view(_current_tab)
	if _current_tab in CHARACTER_TABS:
		AudioManager.play_sfx("zone_transition")
		_present_hero(false)
		if _current_tab == Tab.INVENTORY:
			_views[Tab.INVENTORY].play_entrance()


## The hero before (-1) or after (1) the current one.
func _cycle_character(step: int) -> void:
	var squad: Array = GameManager.party.squad
	_select_character(squad[posmod(squad.find(_current_character_id) + step, squad.size())])


## The camera goes to the hero, who moves; their name lands on the page.
func _present_hero(from_camp: bool) -> void:
	_stage.go(_current_character_id, _CAMERA_TIME if from_camp else _CAMERA_TIME * 0.8)
	_stage.strike(_current_character_id)
	_plate.setup(_current_character_id, true)


func _on_item_landed(at: Vector2) -> void:
	var before: Dictionary = _plate.get_shown_stats()
	_plate.refresh()
	_plate.celebrate(before)
	_stage.flare()
	_stage.strike(_current_character_id)
	_sparks.spray(at, 40, Vector2(300, -240))


func _on_spells_discovered(character_id: String, _recipes: Array[SpellRecipe]) -> void:
	if _is_open:
		_stage.flare()
		_stage.strike(character_id)
		_sparks.spray(_root.size / 2.0, 90, Vector2(420, -260))


## From the Spells page: the backpack, with this item lit.
func _on_item_requested(item: GridInventory.PlacedItem) -> void:
	open_tab(Tab.INVENTORY, false)
	_views[Tab.INVENTORY].point_at(item)


# ---------------------------------------------------------------------------
# Short facts under the entries of the camp
# ---------------------------------------------------------------------------

func _refresh_subtitles() -> void:
	var stash: int = GameManager.party.stash.size()
	_home.set_subtitle(Tab.INVENTORY, "Backpacks, and %d item%s in the stash" % [
		stash, "" if stash == 1 else "s"])
	_home.set_subtitle(Tab.SPELLS, _summarise_spells())
	_home.set_subtitle(Tab.PASSIVES, "%d gold to spend" % GameManager.gold)
	var quests: Array = QuestManager.get_active_quests()
	_home.set_subtitle(Tab.QUESTS,
		quests[0].display_name if not quests.is_empty() else "No quest in progress")
	_home.set_subtitle(Tab.GLOSSARY, "Still to be written")
	_home.set_subtitle(Tab.OPTIONS, "Save, load, sound, screen")


func _summarise_spells() -> String:
	var party: Party = GameManager.party
	var spells: int = 0
	var unseen: int = 0
	for id in party.squad:
		if party.grid_inventories.has(id):
			spells += SpellBook.get_castable_skills(party.grid_inventories[id]).size()
		unseen += party.unseen_recipes.get(id, []).size()
	var text: String = "%d spell%s ready" % [spells, "" if spells == 1 else "s"]
	return text + (", %d new" % unseen if unseen > 0 else "")


func _refresh_gold() -> void:
	_gold.text = "%d gold" % GameManager.gold


# ---------------------------------------------------------------------------
# Options
# ---------------------------------------------------------------------------

func _create_options_view() -> Control:
	var container := Control.new()
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_content_area.add_child(container)

	var opt_list: VBoxContainer = UiKit.vbox(DesignTokens.GAP_M)
	opt_list.custom_minimum_size = Vector2(420, 0)
	container.add_child(opt_list)

	for opt in [["Quick Save", "quick_save"], ["Save to Slot", "save"], ["Load", "load"], ["Settings", "settings"], ["Quit to Menu", "quit"]]:
		var btn := Button.new()
		btn.text = opt[0]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UIThemes.set_font_size(btn, 24)
		btn.custom_minimum_size = Vector2(0, 56)
		btn.pressed.connect(_on_option_pressed.bind(opt[1]))
		opt_list.add_child(btn)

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

## Keys of the open menu, before the controls get them.
func _input(event: InputEvent) -> void:
	if not _is_open or not event.is_pressed() or _is_typing() or TutorialManager.is_showing():
		return
	if _current_tab == HOME:
		_home_input(event)
		return
	var key: InputEventKey = event as InputEventKey
	if key == null or key.echo:
		return
	if key.keycode == KEY_TAB and _current_tab in [Tab.INVENTORY, Tab.SPELLS]:
		open_tab(Tab.SPELLS if _current_tab == Tab.INVENTORY else Tab.INVENTORY)
	elif key.physical_keycode == KEY_Q and _current_tab in CHARACTER_TABS:
		_cycle_character(-1)
	elif key.physical_keycode == KEY_E and _current_tab in CHARACTER_TABS:
		_cycle_character(1)
	else:
		return
	get_viewport().set_input_as_handled()


func _home_input(event: InputEvent) -> void:
	if event.is_action("move_down") or event.is_action("ui_down"):
		_home.move_selection(1)
	elif event.is_action("move_up") or event.is_action("ui_up"):
		_home.move_selection(-1)
	elif event.is_echo():
		return
	elif event.is_action("ui_accept") or event.is_action("interact"):
		_home.confirm()
	else:
		return
	get_viewport().set_input_as_handled()


func _is_typing() -> bool:
	var focused: Control = get_viewport().gui_get_focus_owner()
	return focused is LineEdit or focused is TextEdit


func _shortcut_input(event: InputEvent) -> void:
	if not event is InputEventKey or event.echo:
		return
	if event.pressed:
		# This Esc closes the tutorial: its release must leave the menu alone.
		if event.keycode == KEY_ESCAPE and TutorialManager.is_showing():
			_swallow_esc_release = true
		return
	if event.keycode == KEY_ESCAPE:
		if _swallow_esc_release:
			_swallow_esc_release = false
			get_viewport().set_input_as_handled()
		elif _is_open:
			_go_back()
			get_viewport().set_input_as_handled()
		return
	if _is_typing() or TutorialManager.is_showing():
		return
	for tab_id in TAB_ACTIONS:
		if event.is_action(TAB_ACTIONS[tab_id]):
			_use_shortcut(tab_id)
			get_viewport().set_input_as_handled()
			return


## A page's key opens it, and closes the menu when it is already open.
func _use_shortcut(tab: int) -> void:
	if _is_open and _current_tab == tab:
		_close()
	elif _is_open or not can_open.is_valid() or can_open.call():
		open_tab(tab)


## Esc: what the page can undo, then the camp, then the game.
func _go_back() -> void:
	if _current_tab == HOME:
		_close()
	elif _views.has(_current_tab) and _views[_current_tab].has_method("handle_back") \
			and _views[_current_tab].handle_back():
		return
	elif _current_tab == Tab.STATS:
		open_tab(Tab.INVENTORY)
	else:
		_show_home()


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
