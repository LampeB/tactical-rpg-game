class_name CampPanel
extends Control
## A zone of the camp menus: a sheet of night coming from one side of the screen. Its
## other side goes down in steps of cubes along the curve of the texts, lit by the fire.
## Covers its parent; slide_to() opens and shuts it.

const SHUT := -200.0  ## the curve and its light are out of the screen too
const SLIDE_TIME := 0.45
const _STEP := 18.0
const _NIGHT_ALPHA := 0.86
const _LIGHT_WIDTH := 4.0
const _FIRE_HEIGHT := 0.62  ## of the screen, where the light is the strongest
const _LIGHT_FALL := 1.5
const _LEAST_LIGHT := 0.12
const _MOST_LIGHT := 0.95

## From its side of the screen to the top and bottom of its lit edge.
var width: float = SHUT:
	set(value):
		width = value
		queue_redraw()

var _from_left: bool
var _tween: Tween = null


func _init(from_left: bool = true) -> void:
	_from_left = from_left
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func slide_to(to: float, time: float = SLIDE_TIME) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "width", to, time)


## Where the lit edge stands at height `y`: the same curve as the texts, in cubes.
func edge_at(y: float) -> float:
	var shift: float = snappedf(CampKit.curve_at(y, size.y), _STEP)
	return (width if _from_left else size.x - width) + shift


func _draw() -> void:
	var last: float = edge_at(0.0)
	for i in range(ceili(size.y / _STEP)):
		var y: float = i * _STEP
		var edge: float = edge_at(y + _STEP / 2.0)
		var start: float = 0.0 if _from_left else edge
		var end: float = edge if _from_left else size.x
		if end > start:
			draw_rect(Rect2(start, y, end - start, _STEP), Color(DesignTokens.INK, _NIGHT_ALPHA))
		_draw_light(edge, last, y)
		last = edge


## The side of a cube, and its top or bottom where the next one is further.
func _draw_light(edge: float, last: float, y: float) -> void:
	var strength: float = 1.0 - absf(y / size.y - _FIRE_HEIGHT) * _LIGHT_FALL
	var light := Color(DesignTokens.FLAME, clampf(strength, _LEAST_LIGHT, _MOST_LIGHT))
	var side: float = edge - _LIGHT_WIDTH if _from_left else edge
	draw_rect(Rect2(side, y, _LIGHT_WIDTH, _STEP), light)
	if last != edge:
		draw_rect(Rect2(minf(edge, last), y - _LIGHT_WIDTH / 2.0, absf(edge - last), _LIGHT_WIDTH), light)
