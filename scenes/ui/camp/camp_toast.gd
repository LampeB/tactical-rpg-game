class_name CampToast
extends Label
## A short message at the bottom of a camp screen, gone after a moment.

const _TIME := 3.0
const _BOTTOM := 74.0

var _tween: Tween = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_override("font", CampKit.READING)
	UIThemes.style_label(self, 28, DesignTokens.FLAME_PALE)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	add_theme_stylebox_override("normal", _make_plate())
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_top = -_BOTTOM
	offset_bottom = -_BOTTOM
	visible = false


func say(message: String) -> void:
	text = message
	reset_size()
	var half_width: float = get_combined_minimum_size().x / 2.0
	offset_left = -half_width  # centred, whatever the last message was
	offset_right = half_width
	visible = true
	modulate.a = 1.0
	CampKit.pop(self, 1.15, 0.2)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, 0.3).set_delay(_TIME)
	_tween.tween_callback(hide)


func _make_plate() -> StyleBoxFlat:
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(DesignTokens.INK, 0.9)
	plate.content_margin_left = 26.0
	plate.content_margin_right = 26.0
	plate.content_margin_top = 6.0
	plate.content_margin_bottom = 8.0
	return plate
