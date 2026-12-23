extends Control
## Passives page of the game menu (docs/passive-skill-tree.md): the map of the
## tree on the hero of the page, the way to the chosen passive and its price.

## The hero learnt something; `at`: where on the screen.
signal learnt(at: Vector2)
## The hero's stats with the passives of the way, then without them.
signal stats_previewed(entity: CombatEntity)
signal preview_ended()

const _Map := preload("res://scenes/menus/camp/passives/passive_map.gd")
const _Detail := preload("res://scenes/menus/camp/passives/passive_detail.gd")
const _MAP_WIDTH := 800.0
const _DETAIL_AT := 826.0
const _NIGHT_SPREAD := 70.0
const _ACTION_ROOM := Vector2(400, 92)
## Arrows only: on AZERTY the key of move_left is also the one of the previous hero.
const _DIRECTIONS := {
	"ui_up": Vector2.UP, "ui_down": Vector2.DOWN, "ui_left": Vector2.LEFT, "ui_right": Vector2.RIGHT,
}

var _character_id: String = ""
var _tree: PassiveTreeData = null
var _selected: String = ""
var _shown: String = ""  ## the one told on the right: pointed at, or selected
var _map: Control = _Map.new()
var _detail: VBoxContainer = _Detail.new()
var _action := BrushAction.new(_ACTION_ROOM)
var _price: Label = CampKit.label("", 28, DesignTokens.FLAME_PALE)
var _summary: Label = CampKit.label("", 26, DesignTokens.FLAME_PALE)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_make_night())
	add_child(_map)
	_map.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_map.offset_right = _MAP_WIDTH
	_map.pointed.connect(_on_pointed)
	_map.picked.connect(_select)
	_map.double_picked.connect(_on_double_picked)
	_detail.position = Vector2(_DETAIL_AT, 0)
	add_child(_detail)
	_summary.position = Vector2(270, -56)
	add_child(_summary)
	_place_at_the_bottom(_price, 146.0)
	_place_at_the_bottom(_action, 100.0)
	_action.pressed.connect(_learn)
	visibility_changed.connect(_on_visibility_changed)


## A pool of night behind the map: the camp and its fire would hide the small tiles.
func _make_night() -> TextureRect:
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(DesignTokens.INK, 0.8), Color(DesignTokens.INK, 0.0)])
	ramp.set_offset(0, 0.55)
	var texture := GradientTexture2D.new()
	texture.gradient = ramp
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	var night := TextureRect.new()
	night.texture = texture
	night.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	night.mouse_filter = Control.MOUSE_FILTER_IGNORE
	night.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	night.offset_left = -_NIGHT_SPREAD
	night.offset_right = _MAP_WIDTH + _NIGHT_SPREAD
	night.offset_top = -_NIGHT_SPREAD
	night.offset_bottom = _NIGHT_SPREAD
	return night


func _place_at_the_bottom(control: Control, up: float) -> void:
	add_child(control)
	control.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	control.offset_left = _DETAIL_AT
	control.offset_top = -up


func setup_embedded(character_id: String) -> void:
	_character_id = character_id
	_tree = PassiveTreeDatabase.get_passive_tree()
	_map.setup(_tree, _starts(), DesignTokens.hero_accent(character_id))
	_refresh_state()
	_select(_suggest())


# ---------------------------------------------------------------------------
# The hero's passives
# ---------------------------------------------------------------------------

func _known() -> Array:
	return GameManager.party.get_unlocked_passives(_character_id)


func _starts() -> Array:
	return GameManager.party.roster[_character_id].starting_passive_nodes


func _route_to(id: String) -> Array[String]:
	return PassiveRoute.find(_tree, _known(), _starts(), id)


func _open_passives() -> Array[String]:
	return PassiveRoute.first_steps(_tree, _known(), _starts())


## What to show first: a passive that can be learnt now.
func _suggest() -> String:
	var open: Array[String] = _open_passives()
	return open[0] if not open.is_empty() else _tree.nodes[0].id


func _refresh_state() -> void:
	_map.show_state(_known(), _open_passives())
	_summary.text = "%d learnt of %d" % [_known().size(), _tree.nodes.size()]


# ---------------------------------------------------------------------------
# The chosen passive
# ---------------------------------------------------------------------------

func _select(id: String) -> void:
	if id != _selected and is_visible_in_tree():
		AudioManager.play_sfx("button_click")
	_selected = id
	_show(id)


## The passive under the cursor is shown, then the chosen one again.
func _on_pointed(id: String) -> void:
	if is_visible_in_tree():  # the cursor also leaves a page that is hidden
		_show(id if not id.is_empty() else _selected)


func _show(id: String) -> void:
	_shown = id
	var route: Array[String] = _route_to(id)
	var steps: Array[PassiveNodeData] = []
	for step in route:
		steps.append(_tree.get_node_by_id(step))
	_map.show_route(_selected, route)
	_detail.show_passive(_tree.get_node_by_id(id), steps, id in _known(),
		DesignTokens.hero_accent(_character_id))
	_offer(route.size())
	if route.is_empty():
		preview_ended.emit()
	else:
		stats_previewed.emit(HeroStats.entity_of(_character_id, null, route))


func _offer(count: int) -> void:
	var cost: int = PassiveRoute.price(_known().size(), count)
	var missing: int = cost - GameManager.gold
	_price.text = "" if count == 0 else "%d gold" % cost if missing <= 0 \
		else "%d gold, %d missing" % [cost, missing]
	_price.add_theme_color_override("font_color",
		DesignTokens.LOSS if missing > 0 else DesignTokens.FLAME_PALE)
	_action.offer("" if count == 0 else "Learn it" if count == 1 else "Learn them all",
		missing <= 0)


func _on_double_picked(id: String) -> void:
	_select(id)
	_learn()


## Buys the way to the passive told on the right, which becomes the chosen one.
func _learn() -> void:
	_selected = _shown
	var route: Array[String] = _route_to(_selected)
	if route.is_empty():
		return
	if not GameManager.spend_gold(PassiveRoute.price(_known().size(), route.size())):
		EventBus.show_message.emit("Not enough gold.")
		return
	for id in route:
		GameManager.party.unlock_passive(_character_id, id)
		EventBus.passive_unlocked.emit(_character_id, id)
	_refresh_state()
	_show(_selected)
	_map.celebrate(route)
	learnt.emit(_map.global_position + _map.place_of(_selected))


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		preview_ended.emit()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_pressed() or TutorialManager.is_showing():
		return
	if event.is_action("ui_accept"):
		if not event.is_echo():
			_learn()
		get_viewport().set_input_as_handled()
		return
	for action in _DIRECTIONS:
		if event.is_action(action):
			_select(_map.neighbour_towards(_shown, _DIRECTIONS[action]))
			get_viewport().set_input_as_handled()
			return
