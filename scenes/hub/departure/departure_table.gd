extends Control
## Departure table (docs/hub-and-missions.md): the one place to leave the
## town from. Missions, story quests, guild contracts and towns are lines on the
## left, places on the relief map, and the selected one is told on the right.
## Setting out accepts the quest if needed and enters its dungeon, which takes the
## place of this screen: leaving the dungeon goes straight back to the town.
## A town already visited is reached by teleportation, at no cost.
## Mission rewards are paid by dungeon_world (MissionLauncher.finish_mission).

const _Stage := preload("res://scenes/hub/departure/map_stage.gd")
const _Row := preload("res://scenes/hub/departure/departure_row.gd")
const _Brief := preload("res://scenes/hub/departure/departure_brief.gd")

const _GROUPS := {
	Departures.Group.MISSIONS: "Missions",
	Departures.Group.STORY: "Story",
	Departures.Group.CONTRACTS: "Contracts",
	Departures.Group.TOWNS: "Towns",
}
const _HINTS := "Up / Down  choose     %s / %s  other lists     " \
	+ "Enter  go     Esc  back to the town"
const _LIST_AT := Vector2(CampKit.SCREEN_MARGIN, 236)
const _ROW_STEP := 72.0
const _BRIEF_AT := -590.0  ## from the right of the screen
const _ACTION_TOP := -190.0  ## from the bottom
## Width of the panels under the list and the brief (CampPanel).
const _LIST_PANEL := 720.0
const _BRIEF_PANEL := 650.0
const _BURN_TIME := 0.6
## The names of the places show only between the list and the brief.
const _TAG_DROP := 96.0  ## under the pawns
const _TAG_LEFT := 860.0
const _TAG_MARGIN := 40.0
const _TAG_BOTTOM := 90.0

var _group: Departures.Group = Departures.Group.MISSIONS
var _rows: Array[Control] = []
var _selected: int = -1
var _leaving: bool = false  ## from "Set out" on
var _tags: Dictionary = {}  # Button -> MapLocationData
var _stage: SubViewportContainer = _Stage.new()
var _group_buttons: Dictionary = {}  # Group -> BrushButton
var _list := Control.new()
var _tag_layer := Control.new()
var _brief: VBoxContainer = _Brief.new()
var _action := BrushAction.new()
var _gold: Label = CampKit.gold_label()
var _sparks := EmberSparks.new()
var _burn := CubeBurn.new()


func _ready() -> void:
	# Opened alone with F6: start a game so that the dungeon has a party
	# (there is no village to go back to then: leave with the game menu).
	if GameManager.party == null or GameManager.party.roster.is_empty():
		GameManager.new_game()
	_build_ui()
	_stage.set_party(GameManager.party.roster.get(GameManager.party.squad[0]))
	open_group(_find_first_group())
	_burn.reveal(_BURN_TIME)
	AudioManager.play_sfx("menu_open")


# ---------------------------------------------------------------------------
# Building
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	var night := ColorRect.new()
	night.color = DesignTokens.INK
	_add_layer(night)
	_add_layer(_stage)
	_add_panel(true, _LIST_PANEL)
	_add_panel(false, _BRIEF_PANEL)
	_add_layer(_tag_layer)
	var heading: Label = CampKit.title("Where to?", 84)
	heading.position = Vector2(CampKit.SCREEN_MARGIN, 30)
	add_child(heading)
	_add_group_buttons()
	_list.position = _LIST_AT
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_list)
	_brief.position = Vector2(_BRIEF_AT, 60)
	_add_corner(Control.PRESET_TOP_RIGHT).add_child(_brief)
	_action.position = Vector2(_BRIEF_AT, _ACTION_TOP)
	_action.pressed.connect(set_out)
	_add_corner(Control.PRESET_BOTTOM_RIGHT).add_child(_action)
	add_child(CampKit.hints_line(_HINTS % [CampKit.key_name(KEY_Q), CampKit.key_name(KEY_E)]))
	add_child(_gold)
	_add_layer(_sparks)
	_add_layer(_burn)


func _add_panel(from_left: bool, width: float) -> void:
	var panel := CampPanel.new(from_left)
	add_child(panel)
	panel.slide_to(width)


func _add_layer(layer: Control) -> void:
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## A point of the screen to place things from.
func _add_corner(preset: Control.LayoutPreset) -> Control:
	var corner := Control.new()
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(corner)
	corner.set_anchors_and_offsets_preset(preset)
	return corner


func _add_group_buttons() -> void:
	var row: HBoxContainer = UiKit.hbox(DesignTokens.GAP_XL)
	row.position = Vector2(CampKit.SCREEN_MARGIN, 156)
	add_child(row)
	for group in _GROUPS:
		var button := BrushButton.new(_GROUPS[group], 30)
		button.pressed.connect(open_group.bind(group))
		row.add_child(button)
		_group_buttons[group] = button


# ---------------------------------------------------------------------------
# The list
# ---------------------------------------------------------------------------

## The first group with something left to do.
func _find_first_group() -> Departures.Group:
	for group in _GROUPS:
		for departure in Departures.list_group(group):
			if _is_to_do(departure):
				return group
	return Departures.Group.MISSIONS


## A mission or quest already done, or accepted with nowhere to go, is not.
func _is_to_do(departure: Departures.Departure) -> bool:
	return departure.state == Departures.State.OPEN \
		or (departure.state == Departures.State.ACTIVE and Departures.can_set_out(departure))


## Lists a group, with `departure_id` selected while it is still to do, else
## the next one to do.
func open_group(group: Departures.Group, departure_id: String = "") -> void:
	if _leaving:
		_light_groups()
		return
	_group = group
	_light_groups()
	for row in _rows:
		row.queue_free()
	_rows.clear()
	_selected = -1
	_gold.text = "%d gold" % GameManager.gold
	var departures: Array[Departures.Departure] = Departures.list_group(group)
	for i in range(departures.size()):
		var row: Control = _Row.new()
		row.setup(departures[i], i)
		row.pointed.connect(_select.bind(i))
		row.confirmed.connect(set_out)
		row.position.y = i * _ROW_STEP
		_list.add_child(row)
		CampKit.slide_in(row, 0.0, 160.0, 0.03 * i)
		_rows.append(row)
	_make_tags(departures)
	_select(_find_next(departures, departure_id))


func _light_groups() -> void:
	for key in _group_buttons:
		_group_buttons[key].light(key == _group)


func _find_next(departures: Array[Departures.Departure], departure_id: String) -> int:
	var first: int = -1
	for i in range(departures.size()):
		if departures[i].id == departure_id and departures[i].state != Departures.State.DONE:
			return i
		if first == -1 and _is_to_do(departures[i]):
			first = i
	return maxi(first, 0)


func _select(index: int) -> void:
	if _leaving or index == _selected:
		return
	if _selected >= 0:
		_rows[_selected].select(false)
		AudioManager.play_sfx("button_click")
	_selected = index
	if index >= _rows.size():
		_selected = -1
		_brief.show_departure(null)
		_action.offer("", false)
		_stage.show_place(null, [] as Array[EnemyData])
		return
	var departure: Departures.Departure = _rows[index].departure
	_rows[index].select(true)
	_brief.show_departure(departure)
	CampKit.slide_in(_brief, _BRIEF_AT, -60.0)
	_stage.show_place(departure.place, departure.enemies)
	_stage.flare(0.4)
	_offer_action(departure)
	_light_tags(departure.place)


func _offer_action(departure: Departures.Departure) -> void:
	if Departures.can_set_out(departure):
		_action.offer(_get_action_name(departure), true)
	elif departure.state == Departures.State.OPEN and departure.quest:
		_action.offer("Accept", true)
	else:
		_action.offer("Locked" if departure.state == Departures.State.LOCKED else "", false)


func _get_action_name(departure: Departures.Departure) -> String:
	return "Teleport" if departure.town and Towns.is_visited(departure.town) else "Set out"


func _get_selected() -> Departures.Departure:
	return _rows[_selected].departure if _selected >= 0 else null


func _get_selected_id() -> String:
	return _get_selected().id if _selected >= 0 else ""


# ---------------------------------------------------------------------------
# Names on the map
# ---------------------------------------------------------------------------

func _make_tags(departures: Array[Departures.Departure]) -> void:
	for tag in _tags:
		tag.queue_free()
	_tags.clear()
	for i in range(departures.size()):
		var place: MapLocationData = departures[i].place
		if place == null or place in _tags.values():
			continue
		var tag := BrushButton.new(place.display_name, 26)
		tag.add_theme_color_override("font_outline_color", DesignTokens.INK)
		tag.add_theme_constant_override("outline_size", 8)
		tag.pressed.connect(_on_tag_pressed.bind(place, i))
		_tag_layer.add_child(tag)
		_tags[tag] = place


func _on_tag_pressed(place: MapLocationData, index: int) -> void:
	if _leaving:
		return
	_select(index)
	_light_tags(place)


func _light_tags(place: MapLocationData) -> void:
	for tag in _tags:
		tag.light(_tags[tag] == place)


func _process(_delta: float) -> void:
	var room := Rect2(_TAG_LEFT, _TAG_MARGIN, size.x + _BRIEF_AT - _TAG_MARGIN - _TAG_LEFT,
		size.y - _TAG_MARGIN - _TAG_BOTTOM)
	for tag in _tags:
		var at: Vector2 = _stage.get_place_on_screen(_tags[tag]) + Vector2(-tag.size.x / 2.0, _TAG_DROP)
		tag.position = at
		tag.visible = room.encloses(Rect2(at, tag.size))


# ---------------------------------------------------------------------------
# Leaving
# ---------------------------------------------------------------------------

func set_out() -> void:
	var departure: Departures.Departure = _get_selected()
	if _leaving or departure == null or SceneManager.is_transitioning():
		return
	if not Departures.can_set_out(departure):
		_accept(departure)
		return
	if departure.town:
		_travel_to(departure.town)
		return
	var data: Dictionary = Departures.prepare(departure)
	if data.is_empty():
		return
	_leave(departure)
	_stage.march(departure.place)
	while TutorialManager.is_showing():  # the first quest explains itself first
		await get_tree().process_frame
	await get_tree().create_timer(_Stage.MARCH_TIME).timeout
	SceneManager.replace_scene(MissionLauncher.DUNGEON_WORLD_SCENE, data)


## By road the first time, then by teleportation.
func _travel_to(town: TownData) -> void:
	_leave(_get_selected())
	if Towns.is_visited(town):
		_stage.teleport(town)
	else:
		_stage.march(town)
	await get_tree().create_timer(_Stage.MARCH_TIME).timeout
	Towns.travel_to(town)


func _leave(departure: Departures.Departure) -> void:
	_leaving = true
	_action.offer(_get_action_name(departure), false)
	AudioManager.play_sfx("item_place")
	_sparks.spray(_action.get_global_rect().get_center(), 60, Vector2(-600, -260))


## A quest settled without travelling.
func _accept(departure: Departures.Departure) -> void:
	if departure.quest == null or departure.state != Departures.State.OPEN:
		return
	QuestManager.accept_quest(departure.id)
	AudioManager.play_sfx("item_place")
	_sparks.spray(_action.get_global_rect().get_center(), 40, Vector2(-300, -200))
	open_group(_group, departure.id)


func _go_back() -> void:
	if not _leaving and not SceneManager.is_transitioning():
		SceneManager.pop_scene()


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed():
		return
	var key: InputEventKey = event as InputEventKey
	if event.is_action("move_down") or event.is_action("ui_down"):
		_move_selection(1)
	elif event.is_action("move_up") or event.is_action("ui_up"):
		_move_selection(-1)
	elif event.is_echo():
		return
	elif event.is_action("escape"):
		_go_back()
	elif event.is_action("ui_accept"):
		set_out()
	elif key and key.physical_keycode == KEY_Q:
		_cycle_group(-1)
	elif key and key.physical_keycode == KEY_E:
		_cycle_group(1)
	else:
		return
	get_viewport().set_input_as_handled()


func _move_selection(step: int) -> void:
	if not _rows.is_empty():
		_select(posmod(_selected + step, _rows.size()))


func _cycle_group(step: int) -> void:
	var groups: Array = _GROUPS.keys()
	open_group(groups[posmod(groups.find(_group) + step, groups.size())])
