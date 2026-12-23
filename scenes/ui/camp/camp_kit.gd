class_name CampKit
extends RefCounted
## Lettering and movements shared by the camp menus (docs/ui-style.md).
## Almendra has digits that read like Roman numerals: numbers use READING.

const TITLE: FontFile = preload("res://assets/ui/fonts/almendra.ttf")
const READING: FontFile = preload("res://assets/ui/fonts/newsreader.ttf")
const _SMALL_CAPS: FontFile = preload("res://assets/ui/fonts/texturina.ttf")
const _SMALL_WEIGHT := 600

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
