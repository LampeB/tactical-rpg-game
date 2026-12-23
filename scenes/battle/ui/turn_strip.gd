class_name TurnStrip
extends Control
## Who plays now and next, from left to right: portraits, the first one bigger.

signal entity_hovered(entity: CombatEntity)
signal entity_unhovered(entity: CombatEntity)

const _NOW_SIDE := 104.0
const _NEXT_SIDE := 62.0
const _GAP := 10.0
const _SHOWN := 8
const _GROWTH := 1.15

var booth: FaceBooth
var _tiles: Array[FighterTile] = []
var _round: Label = CampKit.label("", 22, DesignTokens.BONE_DIM)
var _current: CombatEntity = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_round)
	_round.add_theme_constant_override("outline_size", 8)
	_round.add_theme_color_override("font_outline_color", DesignTokens.INK)


func refresh(order: Array, current: CombatEntity, round_number: int) -> void:
	for tile in _tiles:
		remove_child(tile)
		tile.queue_free()
	_tiles.clear()
	var left: float = 0.0
	for i in range(mini(order.size(), _SHOWN)):
		var side: float = _NOW_SIDE if i == 0 else _NEXT_SIDE
		_add_tile(order[i], left, side)
		left += side + _GAP
	_round.text = "Round %d" % round_number
	_round.position = Vector2(left + _GAP, 16)
	if not order.is_empty() and order[0] == current and current != _current:
		_current = current
		CampKit.pop(_tiles[0], 1.35)


func _add_tile(entity: CombatEntity, left: float, side: float) -> void:
	var tile := FighterTile.new(entity, booth.get_face(entity) if booth else null, side)
	tile.position.x = left
	tile.mouse_entered.connect(func() -> void: entity_hovered.emit(entity))
	tile.mouse_exited.connect(func() -> void: entity_unhovered.emit(entity))
	add_child(tile)
	_tiles.append(tile)


func clear_highlights() -> void:
	for tile in _tiles:
		_light(tile, false)


## Lights every turn of a fighter.
func highlight_entity(entity: CombatEntity, active: bool) -> void:
	for tile in _tiles:
		if tile.entity == entity:
			_light(tile, active)


func _light(tile: FighterTile, on: bool) -> void:
	tile.rim = DesignTokens.FLAME_SOFT if on else Color.TRANSPARENT
	tile.scale = Vector2.ONE * (_GROWTH if on else 1.0)
	tile.z_index = 1 if on else 0
