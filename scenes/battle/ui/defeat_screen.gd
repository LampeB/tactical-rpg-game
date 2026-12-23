class_name DefeatScreen
extends CanvasLayer
## The party has fallen: a save, the main menu or the desktop.

const _MAIN_MENU := "res://scenes/main_menu/main_menu.tscn"
const _LOAD := "Load a save"
const _LEFT := 74.0
const _WORD_TOP := 220.0
const _NOTE_TOP := 470.0
const _LIST_TOP := 560.0
const _FADE_TIME := 0.4

var _list := BrushList.new()
var _can_load: bool


func _init(can_load: bool) -> void:
	layer = 20
	_can_load = can_load


func _ready() -> void:
	var night := ColorRect.new()  # also stops the clicks meant for the arena
	night.color = Color(DesignTokens.INK, 0.8)
	night.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(night)
	night.modulate.a = 0.0
	create_tween().tween_property(night, "modulate:a", 1.0, _FADE_TIME)
	var word: Label = CampKit.title("Defeat", 190, DesignTokens.FLAME)
	word.position.y = _WORD_TOP
	add_child(word)
	CampKit.slide_in(word, _LEFT, 300.0)
	var note: Label = CampKit.label("Your party has fallen.", 32)
	note.position = Vector2(_LEFT, _NOTE_TOP)
	add_child(note)
	_list.position = Vector2(_LEFT - 24.0, _LIST_TOP)
	_list.chosen.connect(_on_chosen)
	add_child(_list)
	var answers: Array[BrushList.Answer] = [
		BrushList.Answer.new("Main menu", "menu"), BrushList.Answer.new("Desktop", "quit")]
	if _can_load:
		answers.push_front(BrushList.Answer.new(_LOAD, "load"))
	_list.offer(answers)


func _on_chosen(index: int) -> void:
	if SceneManager.is_transitioning():
		return
	var action: String = _list.answers[index].action
	if action == "quit":
		get_tree().quit()
		return
	SceneManager.clear_stack()
	SceneManager.replace_scene(_MAIN_MENU, {"page": "load"} if action == "load" else {})
