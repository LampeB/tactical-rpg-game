extends RefCounted
## Every setting of the game, by section of the options page.

const _Setting := preload("res://scenes/menus/camp/options/game_setting.gd")

const _ON_OFF: Array[String] = ["Off", "On"]
const _WINDOW_MODES: Array[String] = ["Windowed", "Borderless Fullscreen", "Exclusive Fullscreen"]
const _SHADOWS: Array[String] = ["Off", "Low", "Medium", "High"]
const _BRIGHTNESS_FROM := 0.5
const _BAR_STEP := 0.1
const _BAR_STEPS := 10
## Keys the player can change: [Input Map action, name, what it does].
const _KEYS: Array[Array] = [
	["move_up", "Move Up", "Walk forward."],
	["move_down", "Move Down", "Walk back."],
	["move_left", "Move Left", "Walk to the left."],
	["move_right", "Move Right", "Walk to the right."],
	["interact", "Interact", "Talk, open, go in."],
	["rotate_item", "Rotate Item", "Turn the item in hand, over a backpack."],
	["open_inventory", "Inventory", "Open the backpacks from anywhere."],
	["open_skills", "Spells", "Open the spells from anywhere."],
	["open_passives", "Passives", "Open the passives from anywhere."],
	["open_stats", "All stats", "Open the stats of a hero from anywhere."],
	["open_quest_log", "Quests", "Open the quests from anywhere."],
	["open_glossary", "Glossary", "Open the glossary from anywhere."],
	["open_options", "Options", "Open this page from anywhere."],
]
## Keys the menus use themselves, by position for Q and E.
const _MENU_KEYS := {
	KEY_Q: "the hero or section before",
	KEY_E: "the next hero or section",
	KEY_F: "finding an item",
	KEY_TAB: "changing side",
	KEY_ENTER: "confirming",
	KEY_SPACE: "confirming",
	KEY_UP: "choosing in a list",
	KEY_DOWN: "choosing in a list",
	KEY_LEFT: "changing a value",
	KEY_RIGHT: "changing a value",
	KEY_DELETE: "discarding",
	KEY_F1: "the debug window",
}


static func make_screen() -> Array[_Setting]:
	var modes: _Setting = _make("Window Mode", "A window, or the whole screen.", _WINDOW_MODES,
		DisplayManager.window_mode, DisplayManager.set_window_mode)
	var shadows: _Setting = _make("Shadow Quality", "Lower is faster.", _SHADOWS,
		DisplayManager.shadow_quality, DisplayManager.set_shadow_quality)
	return [
		_make_language(),
		modes,
		_make_resolution(),
		_make("VSync", "Follows the rhythm of the screen, so that the picture does not tear.",
			_ON_OFF, int(DisplayManager.vsync_enabled),
			func(index: int) -> void: DisplayManager.set_vsync(index == 1)),
		_make_brightness(),
		shadows,
		_make_font_size(),
		_make("Colorblind Palette", "Rarity colours that are easier to tell apart.", _ON_OFF,
			int(DisplayManager.colorblind_mode),
			func(index: int) -> void: DisplayManager.set_colorblind_mode(index == 1)),
		_make("Developer tools", "F1 gives gold and items. Adds the editors to the main menu, and the outlines of the fighters in a fight.", _ON_OFF,
			int(DisplayManager.debug_mode),
			func(index: int) -> void: DisplayManager.set_debug_mode(index == 1)),
	]


static func make_sound() -> Array[_Setting]:
	return [
		_make_volume("Master", "Everything you hear.", db_to_linear(AudioManager.master_volume_db),
			func(volume: float) -> void: AudioManager.master_volume_db = linear_to_db(volume)),
		_make_volume("Music", "The music alone.", AudioManager.music_volume,
			func(volume: float) -> void: AudioManager.music_volume = volume),
		_make_volume("SFX", "Steps, hits, spells and menus.", AudioManager.sfx_volume,
			func(volume: float) -> void: AudioManager.sfx_volume = volume),
		_make_volume("Ambient", "What is heard around the party.", AudioManager.ambient_volume,
			func(volume: float) -> void: AudioManager.ambient_volume = volume),
	]


static func make_keys() -> Array[_Setting]:
	var settings: Array[_Setting] = []
	for key in _KEYS:
		var setting: _Setting = _make(key[1], key[2], [], 0, Callable())
		setting.action = key[0]
		settings.append(setting)
	return settings


## What else the key of `action` does, "" when nothing.
static func find_same_key(action: String) -> String:
	for key in _KEYS:
		var other: String = key[0]
		if other == action:
			continue
		for event in InputMap.action_get_events(action):
			if InputMap.event_is_action(event, other):
				return key[1]
	for event in InputMap.action_get_events(action):
		var pressed: InputEventKey = event as InputEventKey
		if pressed == null:
			continue
		for menu_key in _MENU_KEYS:
			if menu_key in [pressed.keycode, pressed.physical_keycode]:
				return _MENU_KEYS[menu_key]
	return ""


static func _make(name: String, about: String, values: Array[String], current: int,
		apply: Callable) -> _Setting:
	var setting := _Setting.new()
	setting.name = name
	setting.about = about
	setting.values = values
	setting.current = current
	setting.apply = apply
	return setting


static func _make_language() -> _Setting:
	var codes: Array = LocaleManager.get_supported_locales()
	var names: Array[String] = []
	for code in codes:
		names.append(LocaleManager.get_locale_display_name(code))
	return _make("Language", "Only a few words are translated for now.", names,
		maxi(codes.find(LocaleManager.current_locale), 0),
		func(index: int) -> void: LocaleManager.set_locale(codes[index]))


static func _make_resolution() -> _Setting:
	var sizes: Array[Vector2i] = DisplayManager.get_available_resolutions()
	var names: Array[String] = []
	for size in sizes:
		names.append("%d x %d" % [size.x, size.y])
	var setting: _Setting = _make("Resolution", "Size of the window. Full screen takes the whole screen.",
		names, maxi(sizes.find(DisplayManager.resolution), 0),
		func(index: int) -> void: DisplayManager.set_resolution(sizes[index].x, sizes[index].y))
	setting.usable = func() -> bool: return DisplayManager.window_mode == 0
	return setting


## 50 % to 150 %.
static func _make_brightness() -> _Setting:
	var names: Array[String] = []
	for i in range(_BAR_STEPS + 1):
		names.append("%d%%" % roundi((_BRIGHTNESS_FROM + i * _BAR_STEP) * 100.0))
	var setting: _Setting = _make("Brightness", "Light of the places you explore.", names,
		clampi(roundi((DisplayManager.brightness - _BRIGHTNESS_FROM) / _BAR_STEP), 0, _BAR_STEPS),
		func(index: int) -> void:
			DisplayManager.set_brightness(_BRIGHTNESS_FROM + index * _BAR_STEP))
	setting.is_bar = true
	return setting


static func _make_font_size() -> _Setting:
	var names: Array[String] = []
	for size in DisplayManager.FONT_SCALE_OPTIONS:
		names.append("%d%%" % size)
	return _make("Font Size", "Size of the texts.", names,
		maxi(DisplayManager.FONT_SCALE_OPTIONS.find(DisplayManager.font_scale), 0),
		func(index: int) -> void:
			DisplayManager.set_font_scale(DisplayManager.FONT_SCALE_OPTIONS[index]))


## `set_volume` takes 0 (silence) to 1.
static func _make_volume(name: String, about: String, volume: float, set_volume: Callable) -> _Setting:
	var names: Array[String] = []
	for i in range(_BAR_STEPS + 1):
		names.append("%d%%" % (i * 10))
	var setting: _Setting = _make(name, about, names,
		clampi(roundi(volume * _BAR_STEPS), 0, _BAR_STEPS),
		func(index: int) -> void:
			set_volume.call(float(index) / _BAR_STEPS)
			AudioManager.save_audio_settings())
	setting.is_bar = true
	return setting
