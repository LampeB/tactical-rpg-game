class_name DefeatScreen
extends CanvasLayer
## The party has fallen: a save, the main menu or the desktop.

const _MAIN_MENU := "res://scenes/main_menu/main_menu.tscn"
const _LOAD := "Load a save"
const _MENU := "Main menu"
const _DESKTOP := "Desktop"
const _LEFT := 74.0
const _WORD_TOP := 250.0
const _ROWS_TOP := 560.0
const _FADE_TIME := 0.4

var _rows: Array[BrushRow] = []
var _choices: PackedStringArray = [_LOAD, _MENU, _DESKTOP]
var _selected: int = -1


func _init() -> void:
	layer = 20


func _ready() -> void:
	if not SaveManager.has_any_save():
		_choices.remove_at(0)
	var night := ColorRect.new()  # also stops the clicks meant for the arena
	night.color = Color(DesignTokens.INK, 0.8)
	night.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(night)
	night.modulate.a = 0.0
	create_tween().tween_property(night, "modulate:a", 1.0, _FADE_TIME)
	var word: Label = CampKit.title("Defeat", 190, DesignTokens.FLAME)
	word.position = Vector2(_LEFT, _WORD_TOP - 30.0)
	add_child(word)
	CampKit.slide_in(word, _LEFT, 300.0)
	var note: Label = CampKit.label("Your party has fallen.", 32)
	note.position = Vector2(_LEFT, _WORD_TOP + 220.0)
	add_child(note)
	for i in range(_choices.size()):
		_add_row(i)
	_select(0)


func _add_row(index: int) -> void:
	var row := BrushRow.new()
	row.fill(_choices[index], "", index)
	row.position = Vector2(_LEFT, _ROWS_TOP + index * (BrushRow.SIZE.y + DesignTokens.GAP_S))
	row.mouse_entered.connect(_select.bind(index))
	row.pointed.connect(_act.bind(index))
	add_child(row)
	CampKit.slide_in(row, _LEFT - 24.0, 200.0, 0.1 + index * 0.04)
	_rows.append(row)


func _select(index: int) -> void:
	if index == _selected:
		return
	if _selected >= 0:
		_rows[_selected].select(false)
		AudioManager.play_sfx("button_click")
	_selected = index
	_rows[index].select(true)


func _act(index: int) -> void:
	if SceneManager.is_transitioning():
		return
	if _choices[index] == _DESKTOP:
		get_tree().quit()
		return
	SceneManager.clear_stack()
	SceneManager.replace_scene(_MAIN_MENU, {"page": "load"} if _choices[index] == _LOAD else {})


func _input(event: InputEvent) -> void:
	if not event.is_pressed():
		return
	if event.is_action("ui_down"):
		_select(posmod(_selected + 1, _rows.size()))
	elif event.is_action("ui_up"):
		_select(posmod(_selected - 1, _rows.size()))
	elif event.is_action_pressed("ui_accept"):
		_act(_selected)
	else:
		return
	get_viewport().set_input_as_handled()
