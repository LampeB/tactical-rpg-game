class_name CubeBrush
extends Control
## A slanted stroke of paint whose two ends are stairs of cubes: what is
## selected in the camp menus. paint() and wipe() animate it.

const PAINT_TIME := 0.3
const WIPE_TIME := 0.12

## Side of a cube, in px.
@export var step: float = 14.0
@export var color: Color = DesignTokens.act_brush:
	set(value):
		color = value
		queue_redraw()
## Changes the shape of the ends.
@export var variant: int = 1
## How far the end breaks up, 0 to 1.
@export var ragged: float = 1.0

## How much of the stroke is painted, 0 to 1.
var painted: float = 0.0:
	set(value):
		painted = value
		queue_redraw()

var _tween: Tween = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func paint(time: float = PAINT_TIME) -> void:
	_to(1.0, time)


func wipe(time: float = WIPE_TIME) -> void:
	_to(0.0, time)


func _to(value: float, time: float) -> void:
	if _tween:
		_tween.kill()
	if not is_inside_tree():
		painted = value
		return
	_tween = create_tween().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "painted", value, time)


func _draw() -> void:
	if painted <= 0.001:
		return
	var rows: int = int(size.y / step)
	var width: float = size.x * painted
	for i in range(rows):
		var y: float = i * step
		var shift: float = (rows - i) * step * 0.45
		var cut: float = _cube(i * 7 + variant, 5) * step * 0.9 * ragged
		var start: float = shift - _cube(i * 3 + variant, 3) * step * 0.6
		draw_rect(Rect2(start, y, maxf(0.0, width - cut), step + 0.6), color)
		if painted > 0.3:  # a loose cube off the end of the row
			var x: float = shift + width - cut + step * (1 + _cube(i + variant * 5, 3) * ragged)
			draw_rect(Rect2(x, y + step * 0.2, step * 0.55, step * 0.55), color)


func _cube(key: int, count: int) -> int:
	return hash(key) % count
