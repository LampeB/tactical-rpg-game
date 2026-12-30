class_name CurveLine
extends Control
## One line of a list, drawn along the curve of the camp menus (CampKit.curve_of).
## The mouse reaches it up to the end of what is drawn.

## False where the list has its own shape.
var is_curved: bool = true

var _line := Control.new()  ## all that is drawn, moved along the curve
var _reach: float = 0.0  ## where the drawing ends, from the start of `_line`


func _init() -> void:
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_line)
	set_notify_transform(true)


func _enter_tree() -> void:
	get_viewport().size_changed.connect(_follow_curve)


func _exit_tree() -> void:
	get_viewport().size_changed.disconnect(_follow_curve)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED or what == NOTIFICATION_READY:
		_follow_curve()


func _follow_curve() -> void:
	_line.position.x = CampKit.curve_of(self) if is_curved else 0.0


func _has_point(at: Vector2) -> bool:
	return Rect2(0.0, 0.0, maxf(size.x, _line.position.x + _reach), size.y).has_point(at)
