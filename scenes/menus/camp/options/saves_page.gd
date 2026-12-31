extends Control
## Saved games, to write or to read: the quick save and the slots on the left,
## what the chosen one holds on the right.

signal message_requested(text: String)
## A game was written; `at` is where to throw sparks.
signal saved(at: Vector2)
## A game was read: the hub can open on it.
signal loaded()

const _LIST_WIDTH := 520.0
const _NAME_ROOM := 175.0
const _BRIEF_AT := -470.0  ## from the right
const _BRIEF_WIDTH := 380.0
const _TEXT_SIZE := 22
const _READING_MSEC := 500
const _ACTION_HEIGHT := BrushAction.ROOM.y
## In letters: the digits of the titles read like Roman ones.
const _NAMES: Array[String] = ["Quick save", "Slot one", "Slot two", "Slot three", "Slot four",
	"Slot five"]
const _QUICK := -1  ## slot of the quick save
const _MONTHS: Array[String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep",
	"Oct", "Nov", "Dec"]

## Set with open().
var _writing: bool = false
var _rows: Array[BrushRow] = []
var _saves: Array[Dictionary] = []  ## what SaveManager knows of each line
var _selected: int = -1
var _version: int = 0  ## 0 is the newest save of the slot
var _erase_armed: bool = false
var _armed_at: int = 0
var _list: VBoxContainer = UiKit.vbox(DesignTokens.GAP_S)
var _brief := CurveBox.new()
var _action := BrushAction.new()
var _erase := BrushButton.new("", 21)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_list)
	_list.custom_minimum_size.x = _LIST_WIDTH
	_brief.add_theme_constant_override("separation", DesignTokens.GAP_S)
	_brief.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_brief)
	_brief.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_brief.offset_left = _BRIEF_AT
	_brief.offset_right = _BRIEF_AT + _BRIEF_WIDTH
	add_child(_action)
	_action.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_action.offset_left = _BRIEF_AT
	_action.offset_right = _BRIEF_AT + _action.custom_minimum_size.x
	_action.offset_top = -_ACTION_HEIGHT
	_action.pressed.connect(_act)
	add_child(_erase)
	_erase.toggle_mode = false
	_erase.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_erase.offset_left = _BRIEF_AT
	_erase.offset_right = _BRIEF_AT
	_erase.offset_top = -_ACTION_HEIGHT - 60.0
	_erase.offset_bottom = -_ACTION_HEIGHT - 20.0
	_erase.pressed.connect(_erase_slot)


## `writing`: saves the game, else reads one.
func open(writing: bool) -> void:
	_writing = writing
	refresh(_QUICK if writing else _find_newest())


## Lists the saves as they are now, `slot` selected.
func refresh(slot: int) -> void:
	for row in _rows:
		_list.remove_child(row)
		row.queue_free()
	_rows.clear()
	_saves = [SaveManager.get_auto_save_meta()]
	_saves.append_array(SaveManager.get_all_slots_meta())
	_selected = -1
	for i in range(_saves.size()):
		var row := BrushRow.new(Vector2(_LIST_WIDTH, BrushRow.SIZE.y))
		row.name_room = _NAME_ROOM
		row.fill(_get_name(i), _describe_short(i), i, _versions(i).is_empty() and not _writing)
		row.pointed.connect(_select.bind(i))
		row.confirmed.connect(_act)
		_list.add_child(row)
		_rows.append(row)
	_select(slot + 1)


## Slot of the last game played.
func _find_newest() -> int:
	var newest: int = _QUICK
	var newest_time: String = ""
	var saves: Array[Dictionary] = [SaveManager.get_auto_save_meta()]
	saves.append_array(SaveManager.get_all_slots_meta())
	for i in range(saves.size()):
		var entries: Array = saves[i].get("entries", [])
		if not entries.is_empty() and str(entries[0].get("timestamp", "")) > newest_time:
			newest_time = entries[0]["timestamp"]
			newest = i - 1
	return newest


func _get_name(index: int) -> String:
	return _NAMES[index]


## Every save kept in a line, newest first.
func _versions(index: int) -> Array:
	return _saves[index].get("entries", [])


func _describe_short(index: int) -> String:
	var entries: Array = _versions(index)
	return "Empty" if entries.is_empty() else _format_when(entries[0])


func _select(index: int) -> void:
	if index == _selected:
		return
	if _selected >= 0:
		_rows[_selected].select(false)
		AudioManager.play_sfx("button_click")
	_selected = index
	_version = 0
	_rows[index].select(true)
	_show_brief()
	_action.offer(_get_action(), true)


func _get_action() -> String:
	if _writing:
		return "Save"
	return "" if _versions(_selected).is_empty() else "Load"


# ---------------------------------------------------------------------------
# What the chosen save holds
# ---------------------------------------------------------------------------

func _show_brief() -> void:
	for child in _brief.get_children():
		_brief.remove_child(child)
		child.queue_free()
	_arm_erase(false)
	var entries: Array = _versions(_selected)
	_erase.visible = not entries.is_empty() and _selected > 0
	if entries.is_empty():
		_brief.add_child(CampKit.label("Nothing is saved here yet.", _TEXT_SIZE, DesignTokens.BONE_DIM))
		return
	var entry: Dictionary = entries[_version]
	_brief.add_child(CampKit.label(_format_when(entry), _TEXT_SIZE, DesignTokens.FLAME_PALE))
	_brief.add_child(CampKit.fitted_title(str(entry.get("location", "")), Vector2(_BRIEF_WIDTH, 52), 40))
	_brief.add_child(CampKit.label(", ".join(entry.get("squad_names", [])), _TEXT_SIZE))
	_brief.add_child(CampKit.label("%s played     %d gold" % [
		format_playtime(entry.get("playtime_seconds", 0.0)), int(entry.get("gold", 0))], _TEXT_SIZE))
	if entries.size() > 1:
		_add_versions(entries)


func _add_versions(entries: Array) -> void:
	if _writing:
		var kept: int = SaveManager.AUTO_HISTORY if _selected == 0 else SaveManager.MAX_HISTORY
		var note: Label = CampKit.label("The last %d saves made here are kept." % kept,
			_TEXT_SIZE, DesignTokens.BONE_DIM)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size.x = _BRIEF_WIDTH
		_brief.add_child(note)
		return
	_brief.add_child(CampKit.title("Earlier saves", 25, DesignTokens.FLAME_PALE))
	for i in range(entries.size()):
		var button := BrushButton.new("%s     %d gold" % [
			_format_when(entries[i]), int(entries[i].get("gold", 0))], 21)
		button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		button.pressed.connect(_choose_version.bind(i))
		_brief.add_child(button)
		button.light(i == _version)


func _choose_version(index: int) -> void:
	_version = index
	AudioManager.play_sfx("button_click")
	_show_brief()


## "2026-12-23T14:32:00" becomes "23 Dec  14:32".
static func _format_when(entry: Dictionary) -> String:
	var timestamp: String = str(entry.get("timestamp", ""))
	if timestamp.is_empty():
		return "Unknown date"
	var when: Dictionary = Time.get_datetime_dict_from_datetime_string(timestamp, false)
	return "%d %s  %02d:%02d" % [when["day"], _MONTHS[when["month"] - 1], when["hour"], when["minute"]]


static func format_playtime(seconds: float) -> String:
	var minutes: int = int(seconds / 60.0)
	@warning_ignore("integer_division")
	var hours: int = minutes / 60
	return "%dh %02dm" % [hours, minutes % 60] if hours > 0 else "%dm" % minutes


# ---------------------------------------------------------------------------
# Saving, loading, erasing
# ---------------------------------------------------------------------------

func _act() -> void:
	if SceneManager.is_transitioning():  # a second click while the next scene comes
		return
	if _get_action().is_empty():
		return
	if _writing:
		_save()
	else:
		_load()


func _save() -> void:
	var slot: int = _selected - 1
	if not (SaveManager.auto_save() if slot == _QUICK else SaveManager.save_to_slot(slot)):
		message_requested.emit("The game could not be saved.")
		return
	AudioManager.play_sfx("item_place")
	message_requested.emit("Game saved!")
	refresh(slot)
	saved.emit(_rows[_selected].global_position + Vector2(300, BrushRow.SIZE.y / 2.0))


func _load() -> void:
	var slot: int = _selected - 1
	var read: bool = SaveManager.load_auto_save(_version) if slot == _QUICK \
		else SaveManager.load_from_slot(slot, _version)
	if read:
		loaded.emit()
	else:
		message_requested.emit("This save cannot be read.")


## The first press only asks.
func _erase_slot() -> void:
	if not _erase_armed:
		_arm_erase(true)
		_armed_at = Time.get_ticks_msec()
		return
	if Time.get_ticks_msec() - _armed_at < _READING_MSEC:
		return  # a double click has not read the question
	SaveManager.delete_slot(_selected - 1)
	AudioManager.play_sfx("menu_close")
	refresh(_selected - 1)


func _arm_erase(on: bool) -> void:
	_erase_armed = on
	_erase.text = "Erase for good?" if on else "Erase"
	_erase.light(on)
	_erase.reset_size()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_pressed() or SceneManager.is_transitioning():
		return
	if not _use_key(event):
		return
	get_viewport().set_input_as_handled()


func _use_key(event: InputEvent) -> bool:
	if event.is_action("ui_down"):
		_select(posmod(_selected + 1, _rows.size()))
	elif event.is_action("ui_up"):
		_select(posmod(_selected - 1, _rows.size()))
	elif event.is_action("ui_left"):
		_move_version(-1)
	elif event.is_action("ui_right"):
		_move_version(1)
	elif event.is_echo():
		return false
	elif event.is_action("ui_accept"):
		_act()
	elif event is InputEventKey and event.keycode == KEY_DELETE and _erase.visible:
		_erase_slot()
	else:
		return false
	return true


func _move_version(step: int) -> void:
	var count: int = _versions(_selected).size()
	if count > 1 and not _writing:
		_choose_version(posmod(_version + step, count))
