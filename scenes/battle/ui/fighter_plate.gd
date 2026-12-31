class_name FighterPlate
extends Control
## One fighter in a fight: portrait, name, health, mana for a hero, blocks and
## status effects. A brush stroke comes under the name of who plays or is aimed at.

enum HighlightType {
	NONE,
	PRIMARY,    ## under the cursor
	SECONDARY,  ## also reached by the action
	INVALID,    ## cannot be aimed at
}

const _HERO_ROOM := Vector2(300, 128)
const _ENEMY_ROOM := Vector2(360, 88)
const _TILE_HERO := 104.0
const _TILE_ENEMY := 72.0
const _GAP := 14.0
const _NUMBER_WIDTH := 56.0
const _RISE := 16.0  ## how far the plate of who plays comes up
const _LOW_HEALTH := 0.3
const _DEAD_ALPHA := 0.4

var _entity: CombatEntity
var _body := Control.new()  ## everything drawn: it moves, the plate does not
var _brush := CubeBrush.new()
var _tile: FighterTile
var _title: Label
var _hp: SlantGauge
var _hp_text: Label
var _mp: SlantGauge
var _mp_text: Label
var _blocks: HFlowContainer
var _marks: HFlowContainer  ## status effects, and the blocks of an enemy
var _is_active: bool = false
var _highlight: HighlightType = HighlightType.NONE
var _shown_hp: int = -1
var _move: Tween = null


func setup(entity: CombatEntity, face: Texture2D) -> void:
	_entity = entity
	custom_minimum_size = _HERO_ROOM if entity.is_player else _ENEMY_ROOM
	size = custom_minimum_size
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.size = size
	add_child(_body)
	var side: float = _TILE_HERO if entity.is_player else _TILE_ENEMY
	var left: float = side + _GAP
	var width: float = size.x - left
	_add_brush(left, width)
	_tile = FighterTile.new(entity, face, side)
	_tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(_tile)
	_title = CampKit.fitted_title(entity.entity_name, Vector2(width, 40), 32)
	_title.position = Vector2(left, -4)
	_outline(_title)
	_body.add_child(_title)
	_hp = _add_gauge(Vector2(left, 42), width - _NUMBER_WIDTH, DesignTokens.MOSS)
	_hp_text = _add_number(Vector2(left, 31), width, 25)
	if entity.is_player:
		_mp = _add_gauge(Vector2(left, 68), width - _NUMBER_WIDTH, DesignTokens.INDIGO)
		_mp_text = _add_number(Vector2(left, 57), width, 22)
	_marks = _add_marks(Vector2(left, 86 if entity.is_player else 60), width)
	_blocks = _add_marks(Vector2(left, -28), width) if entity.is_player else _marks
	refresh()


func refresh() -> void:
	if _entity == null:
		return
	var is_first: bool = _shown_hp < 0
	_hp.show_value(_entity.current_hp, _entity.max_hp, is_first)
	_hp_text.text = str(_entity.current_hp)
	var is_low: bool = _entity.current_hp <= _entity.max_hp * _LOW_HEALTH
	_hp.color = DesignTokens.FLAME if is_low else DesignTokens.MOSS
	if _shown_hp > _entity.current_hp:
		_shake()
	_shown_hp = _entity.current_hp
	if _mp:
		_mp.show_value(_entity.current_mp, _entity.max_mp, is_first)
		_mp_text.text = str(_entity.current_mp)
	_body.modulate.a = _DEAD_ALPHA if _entity.is_dead else 1.0
	tooltip_text = _describe()
	_refresh_marks()


func _describe() -> String:
	var health: String = "%s: %d of %d health" % [
		_entity.entity_name, _entity.current_hp, _entity.max_hp]
	if not _entity.is_player:
		return health
	return "%s, %d of %d mana" % [health, _entity.current_mp, _entity.max_mp]


## Whether it is this fighter's turn.
func set_active(on: bool) -> void:
	if on == _is_active:
		return
	_is_active = on
	if _entity.is_player:
		_slide_to(-_RISE if on else 0.0)
	_refresh_brush()


func set_highlight(type: HighlightType) -> void:
	if type == _highlight:
		return
	_highlight = type
	_refresh_brush()


func get_global_center() -> Vector2:
	return global_position + size / 2.0


func _refresh_brush() -> void:
	match _highlight:
		HighlightType.PRIMARY:
			_brush.color = DesignTokens.act_brush
		HighlightType.SECONDARY:
			_brush.color = Color(DesignTokens.act_brush, 0.6)
		HighlightType.INVALID:
			_brush.color = Color(DesignTokens.INK, 0.8)
		_:
			_brush.color = FighterTile.color_of(_entity)
	_title.add_theme_color_override("font_color", DesignTokens.on_brush(_brush.color))
	_title.add_theme_color_override("font_outline_color", DesignTokens.edge_on_brush(_brush.color))
	if _is_active or _highlight != HighlightType.NONE:
		_brush.paint(0.2)
	else:
		_brush.wipe()


func _slide_to(height: float) -> void:
	if _move:
		_move.kill()
	_move = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_move.tween_property(_body, "position", Vector2(0, height), 0.25)


func _shake() -> void:
	if not is_inside_tree():
		return
	if _move:
		_move.kill()
	var rest := Vector2(0, -_RISE if _is_active and _entity.is_player else 0.0)
	_move = create_tween()
	for shift: float in [-9.0, 7.0, -4.0, 0.0]:
		_move.tween_property(_body, "position", rest + Vector2(shift, 0), 0.05)


# ---------------------------------------------------------------------------
# Blocks and status effects
# ---------------------------------------------------------------------------

func _refresh_marks() -> void:
	for row: HFlowContainer in [_blocks, _marks]:
		for mark in row.get_children():
			row.remove_child(mark)
			mark.queue_free()
	_add_block(_entity.physical_armor, "Armor", DesignTokens.BLOCK_ARMOR)
	_add_block(_entity.spirit_shield, "Spirit", DesignTokens.BLOCK_SPIRIT)
	_add_block(_entity.shield_hp, "Shield", DesignTokens.CELL_GOLD)
	for effect in _entity.status_effects:
		var data: StatusEffectData = effect.data
		_add_mark("%s %d" % [data.display_name, effect.remaining_turns],
			DesignTokens.CELL_VALID if _is_good(data) else DesignTokens.CELL_INVALID,
			"%s, %d more turns" % [data.display_name, effect.remaining_turns])
	for effect in _entity.active_gem_status_effects:
		if effect.duration_turns > 0:
			var title: String = Enums.get_status_effect_name(effect.effect_type)
			_add_mark("%s %d" % [title, effect.duration_turns],
				DesignTokens.STATUS_COLORS.get(effect.effect_type, DesignTokens.CELL_INVALID), title)


func _is_good(data: StatusEffectData) -> bool:
	if data.tick_heal > 0 or data.speed_multiplier > 1.0 \
			or data.category in [Enums.StatusCategory.PROTECTION, Enums.StatusCategory.IMMUNITY]:
		return true
	return data.stat_modifiers.any(func(modifier: StatModifier) -> bool: return modifier.value > 0.0)


func _add_block(amount: int, title: String, color: Color) -> void:
	if amount > 0:
		_add_mark("%s %d" % [title, amount], color, "%s: stops %d damage" % [title, amount], _blocks)


func _add_mark(text: String, color: Color, tip: String,
		row: HFlowContainer = _marks) -> void:
	var mark: Label = CampKit.label(text, 18)
	var plate := StyleBoxFlat.new()
	plate.bg_color = color
	plate.content_margin_left = 8.0
	plate.content_margin_right = 8.0
	plate.skew = Vector2(0.2, 0.0)
	mark.add_theme_stylebox_override("normal", plate)
	mark.tooltip_text = tip
	mark.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(mark)


# ---------------------------------------------------------------------------
# Pieces
# ---------------------------------------------------------------------------

func _add_brush(left: float, width: float) -> void:
	_brush.step = 8.0
	_brush.position = Vector2(left - 26, 0)
	_brush.size = Vector2(width + 20, 34)
	_brush.variant = hash(_entity.entity_name) % 7
	_body.add_child(_brush)


func _add_marks(at: Vector2, width: float) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", DesignTokens.GAP_S)
	row.add_theme_constant_override("v_separation", DesignTokens.GAP_S)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.position = at
	row.size.x = width
	_body.add_child(row)
	return row


func _add_gauge(at: Vector2, width: float, color: Color) -> SlantGauge:
	var gauge := SlantGauge.new(Vector2(width, 12))
	gauge.position = at
	gauge.color = color
	_body.add_child(gauge)
	return gauge


## Right aligned, after its gauge.
func _add_number(at: Vector2, width: float, font_size: int) -> Label:
	var number: Label = CampKit.label("", font_size)
	number.position = at
	number.size = Vector2(width - 4, 34)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_outline(number)
	_body.add_child(number)
	return number


func _outline(label: Label) -> void:
	label.add_theme_constant_override("outline_size", 7)
	label.add_theme_color_override("font_outline_color", DesignTokens.INK)
