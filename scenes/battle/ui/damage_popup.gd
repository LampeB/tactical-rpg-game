extends Label
## Number that jumps out of who is hit or healed, then rises and fades.

const _SIZE := 58
const _CRIT_SIZE := 92
const _TIME := 0.8
const _RISE := 90.0


func _init() -> void:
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
	position -= size / 2.0
	CampKit.pop(self, 1.7, 0.2)
	var tween: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "position", position + Vector2(randf_range(-20, 20), -_RISE), _TIME)
	tween.tween_property(self, "modulate:a", 0.0, 0.3).set_delay(_TIME - 0.3)
	tween.chain().tween_callback(queue_free)
