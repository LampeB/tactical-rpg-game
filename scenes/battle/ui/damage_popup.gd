extends Label
## Number that jumps out of who is hit or healed, then rises and fades.

const _SIZE := 58
const _CRIT_SIZE := 92
const _TIME := 0.8
const _RISE := 90.0

var _camera: Camera3D = null
var _world_pos: Vector3 = Vector3.ZERO
var _offset: Vector2 = Vector2.ZERO  ## from the point of the arena to the number


func _init() -> void:
	process_priority = BattleLens.PROCESS_ORDER + 1  # follows the picture of this frame
	add_theme_font_override("font", CampKit.READING)
	add_theme_color_override("font_outline_color", DesignTokens.INK)
	add_theme_constant_override("outline_size", 14)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(amount: int, popup_type: Enums.PopupType = Enums.PopupType.DAMAGE) -> void:
	var font_size: int = _SIZE
	var color: Color = DesignTokens.BONE
	text = str(amount)
	match popup_type:
		Enums.PopupType.CRIT:
			text = "%d!" % amount
			color = DesignTokens.FLAME_SOFT
			font_size = _CRIT_SIZE
		Enums.PopupType.HEAL:
			text = "+%d" % amount
			color = DesignTokens.GAIN
		Enums.PopupType.BLOCKED:
			text = "%d blocked" % amount
			color = DesignTokens.INDIGO
	UIThemes.style_label(self, font_size, color)
	reset_size()
	_offset -= size / 2.0
	_follow()
	CampKit.pop(self, 1.7, 0.2)
	var tween: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "_offset", _offset + Vector2(randf_range(-20, 20), -_RISE), _TIME)
	tween.tween_property(self, "modulate:a", 0.0, 0.3).set_delay(_TIME - 0.3)
	tween.chain().tween_callback(queue_free)


## Keeps the number on a point of the arena while the camera moves. Call before setup().
func pin_to(camera: Camera3D, world_pos: Vector3, offset: Vector2) -> void:
	_camera = camera
	_world_pos = world_pos
	_offset = offset


## Leaves the number at a place of the screen. Call before setup().
func place_at(screen_pos: Vector2) -> void:
	_offset = screen_pos


func _process(_delta: float) -> void:
	_follow()


func _follow() -> void:
	if not is_instance_valid(_camera):
		position = _offset
		return
	visible = not _camera.is_position_behind(_world_pos)
	position = _camera.unproject_position(_world_pos) + _offset
