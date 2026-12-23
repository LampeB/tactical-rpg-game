class_name SlantGauge
extends Control
## A slanted bar. What was just lost stays lit for a moment before it melts.

const _SLANT := 0.55  ## shift of the top edge, as a share of the height
const _MELT_DELAY := 0.25
const _MELT_TIME := 0.35

var color: Color = DesignTokens.MOSS:
	set(value):
		color = value
		queue_redraw()

var _share: float = 1.0
var _ghost: float = 1.0
var _tween: Tween = null


func _init(room: Vector2) -> void:
	custom_minimum_size = room
	size = room
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_value(value: int, maximum: int, at_once: bool = false) -> void:
	var share: float = clampf(float(value) / maxf(1.0, maximum), 0.0, 1.0)
	if is_equal_approx(share, _share) and not at_once:
		return
	var is_loss: bool = share < _share
	_share = share
	if _tween:
		_tween.kill()
	if at_once or not is_loss or not is_inside_tree():
		_set_ghost(share)
		return
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_set_ghost, _ghost, share, _MELT_TIME).set_delay(_MELT_DELAY)
	queue_redraw()


func _set_ghost(value: float) -> void:
	_ghost = value
	queue_redraw()


func _draw() -> void:
	_draw_band(1.0, Color(DesignTokens.INK, 0.75))
	_draw_band(_ghost, DesignTokens.FLAME_PALE)
	_draw_band(_share, color)


func _draw_band(share: float, fill: Color) -> void:
	var slant: float = size.y * _SLANT
	var end: float = (size.x - slant) * share
	if end < 1.0:
		return
	draw_colored_polygon(PackedVector2Array([Vector2(slant, 0), Vector2(slant + end, 0),
		Vector2(end, size.y), Vector2(0, size.y)]), fill)
