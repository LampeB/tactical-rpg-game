class_name BrushAction
extends Button
## The one main action of a camp screen: a big word on a brush stroke.

const ROOM := Vector2(330, 72)
const _TEXT_SIZE := 42

var _brush := CubeBrush.new()
var _tween: Tween = null


func _init(room: Vector2 = ROOM) -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = room
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN  # the word stays on its brush
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_theme_font_override("font", CampKit.TITLE)
	var lettering: Color = DesignTokens.on_brush(_brush.color)
	UIThemes.style_button(self, _TEXT_SIZE, lettering)
	add_theme_color_override("font_hover_color", lettering)
	add_theme_color_override("font_pressed_color",
		DesignTokens.act_pale if lettering == DesignTokens.BONE else lettering)
	add_theme_color_override("font_disabled_color", DesignTokens.BONE_DIM)
	_brush.show_behind_parent = true
	_brush.step = 11.0
	_brush.size = room - Vector2(32, 0)
	_brush.variant = 6
	add_child(_brush)
	mouse_entered.connect(_swell.bind(1.06))
	mouse_exited.connect(_swell.bind(1.0))


## Shows what the button does, painted when it can be pressed.
func offer(word: String, enabled: bool) -> void:
	text = word
	disabled = not enabled
	visible = not word.is_empty()
	if enabled:
		_brush.painted = 0.0
		_brush.paint()
	else:
		_brush.wipe()


func _swell(to: float) -> void:
	pivot_offset = size / 2.0
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector2.ONE * (1.0 if disabled else to), 0.15)
