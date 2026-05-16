extends Camera3D
## Camera controller for dungeon scenes. Reads a CameraAnchor Marker3D from
## the active section and smoothly interpolates to its position and rotation.

func move_to_section_anchor(section: Node3D) -> void:
	var anchor: Marker3D = section.find_child("CameraAnchor", false, false) as Marker3D
	if not anchor:
		DebugLogger.log_error(
			"CameraAnchor not found in section '%s'" % section.name, "DungeonCamera")
		return
	var tween: Tween = create_tween()
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_parallel(true)
	tween.tween_property(self, "global_position", anchor.global_position, 0.5)
	tween.tween_property(self, "global_rotation", anchor.global_rotation, 0.5)
