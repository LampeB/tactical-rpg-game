class_name CounterScreen
extends Control
## A screen of its own around an inventory page (merchant, forge, loot): the hero by
## the fire on the left, the page over it, and someone behind their counter.

const _HeroTabs := preload("res://scenes/menus/camp/hero_tabs.gd")
const _HeroPlate := preload("res://scenes/menus/camp/hero_plate.gd")
const _PLATE_TOP := -366.0
const _CAMERA_TIME := 0.8
const _BURN_TIME := 0.6
const _GOLD_SPARKS := 26
const _SIGN_BOTTOM := 110.0
const _GREETING_TIME := 0.6

var _character_id: String = ""
var _stage := CampStage.new()
var _tabs: HBoxContainer = _HeroTabs.new()
var _plate: Control = _HeroPlate.new()
var _front := Control.new()  ## everything over the camp
var _page: Control  ## inventory page (counter_panel.gd)
var _sign: Label = CampKit.title("", 170)  ## name of the place, shown on the way in
var _hints: Label = CampKit.hints_line()
var _gold: Label = CampKit.gold_label()
var _sparks := EmberSparks.new()
var _banner := SpellBanner.new()
var _toast := CampToast.new()
var _burn := CubeBurn.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_add_layer(_stage)
	_add_layer(_front)
	_add_shades()
	_add_plate()
	_page = _make_page()
	_add_layer(_page, _front)
	_page.stats_previewed.connect(_plate.show_preview)
	_page.preview_ended.connect(_plate.clear_preview)
	_page.item_landed.connect(_on_item_landed)
	_front.add_child(_hints)
	_front.add_child(_gold)
	_add_layer(_sign)
	_sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sign.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_sign.offset_bottom = -_SIGN_BOTTOM
	_add_layer(_sparks)
	add_child(_banner)
	add_child(_toast)
	_add_layer(_burn)
	EventBus.gold_changed.connect(func(_amount: int) -> void: _refresh_gold())
	EventBus.show_message.connect(_toast.say)
	_refresh_gold()


## The inventory page of this screen.
func _make_page() -> Control:
	return null


func _add_layer(layer: Control, parent: Control = self) -> void:
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _add_shades() -> void:
	var left: TextureRect = CampKit.side_shade(true)
	left.anchor_right = 0.55
	left.modulate.a = 0.45
	_front.add_child(left)
	var right: TextureRect = CampKit.side_shade(false)
	right.anchor_left = 0.28
	right.modulate.a = 0.8
	_front.add_child(right)


func _add_plate() -> void:
	_plate.has_stats_page = false
	_front.add_child(_plate)
	_plate.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_plate.offset_left = CampKit.SCREEN_MARGIN
	_plate.offset_top = _PLATE_TOP
	_tabs.position = Vector2(CampKit.SCREEN_MARGIN, 46)
	_tabs.hero_selected.connect(select_hero)
	_front.add_child(_tabs)


## Opens on the keeper and the name of the place, then goes to the first hero.
func _open(title: String, hints: String, counter: String) -> void:
	_hints.text = hints + "     %s / %s  hero     Esc  leave" % [
		CampKit.key_name(KEY_Q), CampKit.key_name(KEY_E)]
	var party: Party = GameManager.party
	_stage.set_squad(party.squad)
	_stage.set_counter(counter)
	_tabs.setup(party.squad, party.roster)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	select_hero(party.squad[0])
	_burn.reveal(_BURN_TIME)
	_greet(title, CampStage.SPOILS if counter == CampStage.SPOILS else CampStage.COUNTER)
	AudioManager.play_sfx("menu_open")


## The page takes no click or key before it shows.
func _greet(title: String, shot: String) -> void:
	_page.process_mode = Node.PROCESS_MODE_DISABLED
	_stage.cut(shot)
	_sign.text = title
	CampKit.pop(_sign, 1.4, 0.4)
	_front.modulate.a = 0.0
	var tween: Tween = create_tween()
	tween.tween_interval(_GREETING_TIME)
	tween.tween_callback(_on_greeted)
	tween.tween_property(_sign, "modulate:a", 0.0, 0.25)
	tween.parallel().tween_property(_front, "modulate:a", 1.0, 0.4)
	tween.tween_callback(func() -> void:
		if not SceneManager.is_transitioning():
			_on_shown())


func _on_greeted() -> void:
	_stage.go(_character_id, _CAMERA_TIME)  # Q or E may have changed the hero meanwhile
	_page.process_mode = Node.PROCESS_MODE_INHERIT
	_page.play_entrance()


## The page can be read (first visit: what it teaches).
func _on_shown() -> void:
	pass


func select_hero(character_id: String) -> void:
	if character_id == _character_id:
		return
	_character_id = character_id
	_tabs.select(character_id)
	_page.setup_embedded(character_id)
	_plate.setup(character_id, true)
	_stage.go(character_id, _CAMERA_TIME)
	_stage.strike(character_id)


func _cycle_hero(step: int) -> void:
	var squad: Array = GameManager.party.squad
	select_hero(squad[posmod(squad.find(_character_id) + step, squad.size())])
	AudioManager.play_sfx("zone_transition")


func _refresh_gold() -> void:
	_gold.text = "%d gold" % GameManager.gold


## Sparks where gold changed hands, and the total jumps.
func _celebrate_trade(_gold_won: int, at: Vector2) -> void:
	_stage.flare(0.6)
	_sparks.spray(at, _GOLD_SPARKS, Vector2(160, -240))
	CampKit.pop(_gold, 1.5)


func _on_item_landed(at: Vector2) -> void:
	var before: Dictionary = _plate.get_shown_stats()
	_plate.refresh()
	_plate.celebrate(before)
	_stage.flare()
	_stage.strike(_character_id)
	_sparks.spray(at, 40, Vector2(300, -240))


# ---------------------------------------------------------------------------
# Keys
# ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or key.echo or TutorialManager.is_showing():
		return
	if key.keycode == KEY_ESCAPE:
		if key.pressed:
			_go_back()
		else:
			_page.forget_dialog_esc()
	elif not key.pressed or get_viewport().gui_get_focus_owner() is LineEdit:
		return
	elif key.keycode == KEY_TAB:
		_page.show_counter(not _page.is_counter_shown())
	elif key.physical_keycode == KEY_Q:
		_cycle_hero(-1)
	elif key.physical_keycode == KEY_E:
		_cycle_hero(1)
	else:
		return
	get_viewport().set_input_as_handled()


## Esc: what the page can undo, then the way out.
func _go_back() -> void:
	if not _page.handle_back() and not SceneManager.is_transitioning():
		_leave()


func _leave() -> void:
	AudioManager.play_sfx("menu_close")
	SceneManager.pop_scene()
