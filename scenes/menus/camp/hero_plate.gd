extends Control
## The hero of the page, bottom left: name on a brush of their colour, backpack,
## HP and MP, main stats. During a drag the stats show what the item would change.

signal all_stats_requested()

const _NAME_SIZE := 140
const _BAR_SIZE := Vector2(170, 7)
const _STATS: Array[Array] = [
	["Attack", Enums.Stat.PHYSICAL_ATTACK], ["Magic", Enums.Stat.MAGICAL_ATTACK],
	["Speed", Enums.Stat.SPEED], ["Defense", Enums.Stat.PHYSICAL_DEFENSE],
	["Resistance", Enums.Stat.MAGICAL_DEFENSE], ["Critical", Enums.Stat.CRITICAL_RATE],
]

var _character_id: String = ""
var _shown: Dictionary = {}  ## stat -> value without the dragged item
var _values: Dictionary = {}  ## stat -> value Label
var _changes: Dictionary = {}  ## stat -> change Label
var _brush := CubeBrush.new()
var _name: Label
var _pack: Label
var _elements: HBoxContainer
var _hp: Dictionary = {}
var _mp: Dictionary = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_brush.step = 20.0
	_brush.position = Vector2(-60, 12)
	add_child(_brush)
	_name = CampKit.title("", _NAME_SIZE)
	_name.position = Vector2(40, -34)
	add_child(_name)
	_elements = UiKit.hbox(DesignTokens.GAP_M)
	_elements.position = Vector2(8, -44)
	add_child(_elements)
	_pack = CampKit.label("", 23, DesignTokens.FLAME_PALE)
	_pack.position = Vector2(8, 150)
	add_child(_pack)
	_hp = _add_gauge(Vector2(8, 186), DesignTokens.MOSS)
	_mp = _add_gauge(Vector2(300, 186), DesignTokens.INDIGO)
	_add_stats()
	EventBus.inventory_changed.connect(_on_backpack_changed)
	EventBus.backpack_expanded.connect(func(id: String, _cells: int) -> void: _on_backpack_changed(id))


## Shows a hero; `entrance` drops the name in place.
func setup(character_id: String, entrance: bool = false) -> void:
	_character_id = character_id
	refresh()
	var hero: CharacterData = GameManager.party.roster.get(character_id)
	if hero == null:
		return
	_name.text = hero.display_name
	_name.reset_size()
	_brush.color = DesignTokens.hero_accent(character_id)
	_brush.size = Vector2(_name.size.x + 80, 124)
	if entrance:
		_brush.painted = 0.0
		_brush.paint(0.4)
		CampKit.pop(_name, 1.6)
	else:
		_brush.painted = 1.0


func refresh() -> void:
	var entity: CombatEntity = HeroStats.entity_of(_character_id)
	if entity == null:
		return
	for i in range(_STATS.size()):
		var stat: Enums.Stat = _STATS[i][1]
		_shown[stat] = _value_of(entity, stat)
	clear_preview()
	_refresh_backpack()
	var party: Party = GameManager.party
	_set_gauge(_hp, "HP", party.get_current_hp(_character_id), entity.max_hp)
	_set_gauge(_mp, "MP", party.get_current_mp(_character_id), entity.max_mp)


## The stats with the dragged item, and by how much they change.
func show_preview(entity: CombatEntity) -> void:
	for stat in _values:
		var change: int = _value_of(entity, stat) - _shown[stat]
		_write(stat, change)


func clear_preview() -> void:
	for stat in _values:
		_write(stat, 0)


## Makes the stats that just went up jump.
func celebrate(before: Dictionary) -> void:
	for stat in _values:
		if _shown[stat] > before.get(stat, _shown[stat]):
			CampKit.pop(_values[stat], 1.8, 0.5)


func get_shown_stats() -> Dictionary:
	return _shown.duplicate()


func _write(stat: Enums.Stat, change: int) -> void:
	var color: Color = DesignTokens.BONE
	if change != 0:
		color = DesignTokens.GAIN if change > 0 else DesignTokens.LOSS
	var unit: String = "%" if stat == Enums.Stat.CRITICAL_RATE else ""
	_values[stat].text = str(_shown[stat] + change) + unit
	_values[stat].add_theme_color_override("font_color", color)
	_changes[stat].text = "%+d" % change if change != 0 else ""
	_changes[stat].add_theme_color_override("font_color", color)


func _value_of(entity: CombatEntity, stat: Enums.Stat) -> int:
	if stat == Enums.Stat.CRITICAL_RATE:
		return int(Constants.BASE_CRITICAL_RATE * 100.0 + entity.get_effective_stat(stat))
	return int(entity.get_effective_stat(stat))


func _refresh_backpack() -> void:
	var inventory: GridInventory = GameManager.party.grid_inventories.get(_character_id)
	for child in _elements.get_children():
		child.queue_free()
	if inventory == null:
		return
	var template: GridTemplate = inventory.grid_template
	_pack.text = "%s, %d cells" % [template.display_name, template.get_total_active_cells()]
	var points: Dictionary = inventory.get_element_points()
	for element in points:
		var icon := TextureRect.new()
		icon.texture = Constants.ELEMENT_ICONS.get(element)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.custom_minimum_size = Vector2(28, 28)
		icon.tooltip_text = "%s points of the gems: they unlock the skills" \
			% Constants.ELEMENT_NAMES.get(element, "?")
		_elements.add_child(icon)
		_elements.add_child(CampKit.label(str(points[element]), 20))


func _add_stats() -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.position = Vector2(8, 216)
	grid.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	grid.tooltip_text = "All stats"
	grid.gui_input.connect(_on_stats_input)
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 0)
	add_child(grid)
	for i in range(_STATS.size()):
		var stat: Enums.Stat = _STATS[i][1]
		var row: HBoxContainer = UiKit.hbox(DesignTokens.GAP_S)
		row.custom_minimum_size = Vector2(188, 0)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(CampKit.label(_STATS[i][0], 21, DesignTokens.BONE_DIM))
		_values[stat] = CampKit.label("", 27)
		row.add_child(_values[stat])
		_changes[stat] = CampKit.label("", 19)
		row.add_child(_changes[stat])
		grid.add_child(row)


func _on_stats_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		all_stats_requested.emit()


func _add_gauge(at: Vector2, color: Color) -> Dictionary:
	var row: HBoxContainer = UiKit.hbox(DesignTokens.GAP_S)
	row.position = at
	var text: Label = CampKit.label("", 19)
	row.add_child(text)
	var bar: ProgressBar = UiKit.bar(0, 1, color, int(_BAR_SIZE.y))
	bar.custom_minimum_size = _BAR_SIZE
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bar)
	add_child(row)
	return {"text": text, "bar": bar}


func _set_gauge(gauge: Dictionary, unit: String, value: int, maximum: int) -> void:
	gauge["text"].text = "%s %d / %d" % [unit, value, maximum]
	gauge["bar"].max_value = maxi(maximum, 1)
	gauge["bar"].value = value


func _on_backpack_changed(character_id: String) -> void:
	if character_id == _character_id and is_visible_in_tree():
		refresh()
