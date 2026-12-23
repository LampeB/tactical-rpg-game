class_name CombatHud
extends CanvasLayer
## Everything drawn over a fight, the same in the dungeon and in the battle scene:
## turn order (top left), enemies (top right), party (bottom right), menu (bottom
## left), and the big words of the start and the end.

const _FightLog := preload("res://scenes/battle/ui/fight_log.gd")
const _MARGIN := 40.0
const _TOP := 34.0
const _WORD_AT := Vector2(0.5, 0.36)  ## share of the screen
const _WORD_TILT := -0.05
const _WORD_ROOM := Vector2(1100, 190)
const _WORD_SIZE := 170
const _ENEMY_ACTION_AT := Vector2(74, -150)

var turn_strip := TurnStrip.new()
var enemy_list: VBoxContainer = UiKit.vbox(DesignTokens.GAP_L)
var party_list: HBoxContainer = UiKit.hbox(DesignTokens.GAP_XL)
var menu := CommandMenu.new()
var fight_log := _FightLog.new()
var popup_layer := CanvasLayer.new()
var booth := FaceBooth.new()

var _word: Control = null
var _word_tween: Tween = null
var _deed: Control = null


func _init() -> void:
	layer = 5


func _ready() -> void:
	add_child(booth)
	turn_strip.booth = booth
	add_child(menu)
	turn_strip.position = Vector2(_MARGIN, _TOP)
	add_child(turn_strip)
	_place(enemy_list, Control.PRESET_TOP_RIGHT)
	enemy_list.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	enemy_list.offset_top = _TOP
	_place(party_list, Control.PRESET_BOTTOM_RIGHT)
	party_list.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	party_list.grow_vertical = Control.GROW_DIRECTION_BEGIN
	party_list.offset_bottom = -20.0
	fight_log.position = Vector2(_MARGIN, 190)
	add_child(fight_log)
	popup_layer.layer = layer + 1
	add_child(popup_layer)


func _place(list: BoxContainer, preset: Control.LayoutPreset) -> void:
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(list)
	list.set_anchors_and_offsets_preset(preset)
	list.offset_right = -_MARGIN
	list.offset_left = -_MARGIN


func add_plate(entity: CombatEntity) -> FighterPlate:
	var plate := FighterPlate.new()
	(party_list if entity.is_player else enemy_list).add_child(plate)
	plate.setup(entity, booth.get_face(entity))
	return plate


func clear_plates() -> void:
	for list: BoxContainer in [party_list, enemy_list]:
		for plate in list.get_children():
			list.remove_child(plate)
			plate.queue_free()


## A big word across the arena; `stay` seconds, 0 to leave it.
func announce(text: String, color: Color, stay: float = 0.0) -> void:
	if _word:
		_word.queue_free()
	if _word_tween:
		_word_tween.kill()
	_word = _make_strip(text, color, _WORD_ROOM, _WORD_SIZE)
	add_child(_word)
	_word.position = get_viewport().get_visible_rect().size * _WORD_AT - _WORD_ROOM / 2.0
	_word.rotation = _WORD_TILT
	CampKit.pop(_word, 1.4)
	if stay > 0.0:
		_word_tween = create_tween()
		_word_tween.tween_property(_word, "modulate:a", 0.0, 0.25).set_delay(stay)
		_word_tween.tween_callback(_word.hide)


## What an enemy does, where the menu of the heroes stands.
func show_deed(entity: CombatEntity, deed: String) -> void:
	hide_deed()
	var words: String = entity.entity_name if deed.is_empty() \
		else "%s: %s" % [entity.entity_name, deed]
	_deed = _make_strip(words, FighterTile.color_of(entity).lightened(0.12), Vector2(700, 80), 56)
	add_child(_deed)
	_deed.position.y = get_viewport().get_visible_rect().size.y + _ENEMY_ACTION_AT.y
	CampKit.slide_in(_deed, _ENEMY_ACTION_AT.x, 200.0)


func hide_deed() -> void:
	if _deed:
		_deed.queue_free()
		_deed = null


func _make_strip(text: String, color: Color, room: Vector2, font_size: int) -> Control:
	var strip := Control.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.size = room
	var words: Label = CampKit.fitted_title(text, room, font_size)
	var brush := CubeBrush.new()
	brush.step = room.y / 9.0
	brush.color = color
	brush.size = Vector2(CampKit.TITLE.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		words.get_theme_font_size("font_size")).x + room.y, room.y)
	brush.position.x = -room.y * 0.6
	if font_size == _WORD_SIZE:
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		brush.position.x = (room.x - brush.size.x) / 2.0 - room.y * 0.2
	strip.add_child(brush)
	strip.add_child(words)
	brush.paint.call_deferred()
	return strip


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_L:
		fight_log.visible = not fight_log.visible
		get_viewport().set_input_as_handled()
