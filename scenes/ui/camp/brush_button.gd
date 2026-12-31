class_name BrushButton
extends Button
## A word on the camp background, painted over by a brush stroke when it is
## pressed (toggle) and lit when hovered. Used for filters and small choices.

const _MARGIN := Vector2(6, 1)
const _CUBE := 7.0
const _NEAT := 0.4  ## end of a bright brush: dark letters must stay on it

var brush: CubeBrush


func _init(label_text: String = "", font_size: int = 20) -> void:
	text = label_text
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, _padding())
	add_theme_font_override("font", CampKit.small_font())
	UIThemes.style_button(self, font_size, DesignTokens.BONE_DIM)
	add_theme_color_override("font_hover_color", DesignTokens.act_soft)
	brush = CubeBrush.new()
	if DesignTokens.on_brush(brush.color) == DesignTokens.INK:
		brush.ragged = _NEAT
	_color_words(false)
	brush.show_behind_parent = true
	add_child(brush)
	toggled.connect(_on_toggled)
	resized.connect(_fit_brush)


## set_pressed_no_signal() that also moves the brush.
func light(on: bool) -> void:
	set_pressed_no_signal(on)
	_on_toggled(on)


func _padding() -> StyleBoxEmpty:
	var box := StyleBoxEmpty.new()
	box.content_margin_left = _MARGIN.x
	box.content_margin_right = _MARGIN.x
	box.content_margin_top = _MARGIN.y
	box.content_margin_bottom = _MARGIN.y
	return box


func _fit_brush() -> void:
	brush.step = size.y / maxf(1.0, roundf(size.y / _CUBE))  # whole cubes, top to bottom
	brush.position = Vector2(-8, 0)
	brush.size = Vector2(size.x + 14, size.y)


func _on_toggled(on: bool) -> void:
	_color_words(on)
	if on:
		brush.paint()
	else:
		brush.wipe()


## The mouse button held down also shows the pressed colour, without a brush.
func _color_words(on_brush: bool) -> void:
	var lettering: Color = DesignTokens.on_brush(brush.color) if on_brush else DesignTokens.BONE
	add_theme_color_override("font_pressed_color", lettering)
	add_theme_color_override("font_hover_pressed_color", lettering)
	add_theme_color_override("font_outline_color",
		DesignTokens.edge_on_brush(brush.color) if on_brush else DesignTokens.INK)
