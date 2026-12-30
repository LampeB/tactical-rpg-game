class_name CampKit
extends RefCounted
## Lettering and movements shared by the camp menus (docs/ui-style.md).
## Almendra has digits that read like Roman numerals: numbers use READING.

const TITLE: FontFile = preload("res://assets/ui/fonts/almendra.ttf")
const READING: FontFile = preload("res://assets/ui/fonts/newsreader.ttf")
const _SMALL_CAPS: FontFile = preload("res://assets/ui/fonts/texturina.ttf")
## Free room on the left of a camp screen.
const SCREEN_MARGIN := 74.0
## How far the texts of the menus lean out at the middle of the screen: they follow
## one soft curve, the same everywhere, rather than a straight edge.
const CURVE := 130.0
const _NIGHT_SPREAD := 70.0
const _SMALL_WEIGHT := 600
const _SMALLEST_SIZE := 18

static var _small: FontVariation = null


## Texturina at the weight of the filters and small buttons.
static func small_font() -> Font:
	if _small == null:
		_small = FontVariation.new()
		_small.base_font = _SMALL_CAPS
		_small.variation_opentype = {"wght": _SMALL_WEIGHT}
	return _small


static func label(text: String, size: int, color: Color = DesignTokens.BONE,
		font: Font = READING) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIThemes.style_label(l, size, color)
	return l


static func title(text: String, size: int, color: Color = DesignTokens.BONE) -> Label:
	return label(text, size, color, TITLE)


## A title that shrinks until it fits in `room`, centred in its height.
static func fitted_title(text: String, room: Vector2, size: int) -> Label:
	var font_size: int = size
	while font_size > _SMALLEST_SIZE \
			and TITLE.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1,
				UIThemes.scaled_font_size(font_size)).x > room.x:
		font_size -= 2
	var l: Label = title(text, font_size)
	l.custom_minimum_size = room
	l.size = room
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


## What the curve adds on the left at height `y` of a screen `height` high.
static func curve_at(y: float, height: float) -> float:
	var from_middle: float = 2.0 * y / height - 1.0
	return CURVE * maxf(0.0, 1.0 - from_middle * from_middle)


## The same for the middle of a node, where it is on the screen now.
static func curve_of(node: Control) -> float:
	if not node.is_inside_tree():
		return 0.0
	var middle: Vector2 = node.get_global_transform() * (node.size / 2.0)
	return curve_at(middle.y, node.get_viewport_rect().size.y)


## The title of a part of a list, ending at `axis` like the names under it, on the curve.
static func list_heading(text: String, axis: float) -> CurveBox:
	var box := CurveBox.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var heading: Label = title(text, 32, DesignTokens.FLAME_PALE)
	heading.custom_minimum_size.x = axis
	heading.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(heading)
	return box


## Night coming from one side of the screen, so that the text on it reads well.
static func side_shade(from_left: bool) -> TextureRect:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	ramp.colors = PackedColorArray([Color(DesignTokens.INK, 0.9), Color(DesignTokens.INK, 0.75),
		Color(DesignTokens.INK, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = ramp
	texture.fill_from = Vector2(0.0 if from_left else 1.0, 0.0)
	texture.fill_to = Vector2(1.0 if from_left else 0.0, 0.0)
	var shade := TextureRect.new()
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return shade


## A pool of night behind what lies between `left` and `right`, on the full height of
## its parent: the camp and its fire stay in the dark there.
static func night_pool(left: float, right: float) -> TextureRect:
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(DesignTokens.INK, 0.8), Color(DesignTokens.INK, 0.0)])
	ramp.set_offset(0, 0.55)
	var texture := GradientTexture2D.new()
	texture.gradient = ramp
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	var night := TextureRect.new()
	night.texture = texture
	night.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	night.mouse_filter = Control.MOUSE_FILTER_IGNORE
	night.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	night.offset_left = left - _NIGHT_SPREAD
	night.offset_right = right + _NIGHT_SPREAD
	night.offset_top = -_NIGHT_SPREAD
	night.offset_bottom = _NIGHT_SPREAD
	return night


## What is printed on the key at this position of a QWERTY keyboard.
static func key_name(key: Key) -> String:
	if DisplayServer.get_name() == "headless":  # it knows no keyboard
		return OS.get_keycode_string(key)
	var label: Key = DisplayServer.keyboard_get_keycode_from_physical(key)
	return OS.get_keycode_string(label if label != KEY_NONE else key)


## The keys that work now, along the bottom of the screen.
static func hints_line(text: String = "") -> Label:
	var hints: Label = label(text, 22, DesignTokens.BONE_DIM)
	hints.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	hints.offset_left = SCREEN_MARGIN
	hints.offset_top = -50.0
	return hints


## The party's gold, in the bottom right corner.
static func gold_label() -> Label:
	var gold: Label = label("", 28, DesignTokens.FLAME_PALE)
	gold.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	gold.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	gold.offset_right = -40.0
	gold.offset_top = -54.0
	return gold


## Slides `node` in from `offset` px on the left while it appears.
static func slide_in(node: Control, target_x: float, offset: float, delay: float = 0.0) -> void:
	node.position.x = target_x - offset
	node.modulate.a = 0.0
	var tween: Tween = node.create_tween().set_parallel()
	tween.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "position:x", target_x, 0.4).set_delay(delay)
	tween.tween_property(node, "modulate:a", 1.0, 0.2).set_delay(delay)


## Drops `node` to its normal size from `from` times that size.
static func pop(node: Control, from: float, time: float = 0.3) -> void:
	node.pivot_offset = node.size / 2.0
	node.scale = Vector2.ONE * from
	var tween: Tween = node.create_tween()
	tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "scale", Vector2.ONE, time)
