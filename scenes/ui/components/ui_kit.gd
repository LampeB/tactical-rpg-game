class_name UiKit
extends RefCounted
## Small builders shared by the screens written in code (docs/ui-style.md).
## Font sizes go through UIThemes so that the font scale setting applies.

const _PIP_ON: Texture2D = preload("res://assets/ui/oak/pip_on.png")
const _PIP_OFF: Texture2D = preload("res://assets/ui/oak/pip_off.png")
const _SLOT_ON: Texture2D = preload("res://assets/ui/oak/slot_on.png")
const MARKER_SIZE := 20


static func label(text: String, size: int = 17, variation: StringName = &"") -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	UIThemes.set_font_size(l, size)
	return l


## Label that wraps to the width of its container.
static func paragraph(text: String, size: int = 17, variation: StringName = &"DimLabel") -> Label:
	var l: Label = label(text, size, variation)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func hbox(separation: int = DesignTokens.GAP_S) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", separation)
	return b


static func vbox(separation: int = DesignTokens.GAP_S) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", separation)
	return b


static func panel(variation: StringName = &"") -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = variation
	return p


## Pushes what follows to the end of a row or a column.
static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Serif heading over a line, with an optional note on the right. `gap_above`
## separates it from the previous section of the same column.
static func section(text: String, note: String = "", gap_above: int = 0) -> VBoxContainer:
	var box: VBoxContainer = vbox(DesignTokens.GAP_XS)
	if gap_above > 0:
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, gap_above)
		box.add_child(gap)
	var row: HBoxContainer = hbox()
	var heading: Label = label(text, 22, &"TitleLabel")
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(heading)
	if not note.is_empty():
		row.add_child(label(note, 16, &"DimLabel"))
	box.add_child(row)
	box.add_child(HSeparator.new())
	return box


## "name ........ value" row; `bonus` is shown before the value, green for a
## gain and orange-red for a loss.
static func stat_row(text: String, value: String, bonus: String = "") -> HBoxContainer:
	var row: HBoxContainer = hbox()
	var name_label: Label = label(text, 17, &"DimLabel")
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	if not bonus.is_empty():
		var bonus_label: Label = label(bonus, 16, &"BoldLabel")
		bonus_label.add_theme_color_override("font_color",
			DesignTokens.EMBER if bonus.begins_with("-") else DesignTokens.MOSS)
		row.add_child(bonus_label)
	row.add_child(label(value, 17, &"BoldLabel"))
	return row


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


## `total` squares, the first `value` filled.
static func pips(value: int, total: int) -> HBoxContainer:
	var row: HBoxContainer = hbox(5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in range(maxi(value, total)):
		row.add_child(_marker(_PIP_ON if i < value else _PIP_OFF))
	return row


## Equipment slot: a square, brass when something is worn, and its name.
static func slot_marker(text: String, filled: bool) -> HBoxContainer:
	var row: HBoxContainer = hbox()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_marker(_SLOT_ON if filled else _PIP_OFF))
	row.add_child(label(text, 16, &"" if filled else &"DimLabel"))
	return row


static func _marker(texture: Texture2D) -> TextureRect:
	var t := TextureRect.new()
	t.texture = texture
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.custom_minimum_size = Vector2(MARKER_SIZE, MARKER_SIZE)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Framed pixel-art portrait.
static func portrait(texture: Texture2D, size: int) -> PanelContainer:
	var frame := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = DesignTokens.EDGE
	style.set_content_margin_all(3)
	frame.add_theme_stylebox_override("panel", style)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var picture := TextureRect.new()
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.custom_minimum_size = Vector2(size, size)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(picture)
	return frame
