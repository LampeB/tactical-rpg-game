class_name UiKit
extends RefCounted
## Small builders shared by the screens written in code (docs/ui-style.md).


static func hbox(separation: int = DesignTokens.GAP_S) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", separation)
	return b


static func vbox(separation: int = DesignTokens.GAP_S) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", separation)
	return b


## Flat gauge without a number.
static func bar(value: float, maximum: float, color: Color, height: int = 10) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = maxf(maximum, 1.0)
	b.value = value
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, height)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_stylebox_override("background", _flat_box(DesignTokens.INSET))
	b.add_theme_stylebox_override("fill", _flat_box(color))
	return b


static func _flat_box(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	return sb
