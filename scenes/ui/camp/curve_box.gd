class_name CurveBox
extends VBoxContainer
## A column whose lines follow the curve of the camp menus (CampKit.curve_of)
## instead of one straight edge. A line with a minimum width keeps it and goes past the
## column by the shift: leave CampKit.CURVE free on the right. Give a wrapped text
## a minimum width, so that its height does not depend on the curve.


func _init() -> void:
	set_notify_transform(true)


func _enter_tree() -> void:
	get_viewport().size_changed.connect(queue_sort)


func _exit_tree() -> void:
	get_viewport().size_changed.disconnect(queue_sort)


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		_bend()
	elif what == NOTIFICATION_TRANSFORM_CHANGED:
		queue_sort()


## After the column has placed its lines.
func _bend() -> void:
	for i in range(get_child_count()):
		var line: Control = get_child(i) as Control
		if line == null or not line.visible:
			continue
		var shift: float = CampKit.curve_of(line)
		fit_child_in_rect(line, Rect2(shift, line.position.y, maxf(0.0, size.x - shift), line.size.y))
