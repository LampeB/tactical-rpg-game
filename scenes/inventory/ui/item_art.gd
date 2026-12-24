class_name ItemArt
extends RefCounted
## Draws an item the same way everywhere: a cut-corner tile in the colour of its
## rarity, its picture, and its name when it has no picture yet.

const EDGE := 3.0
const _NAME_OUTLINE := 5
const TILE_NIGHT := Color("1b1720")
const _GLOW := 0.62
const _COMMON_GLOW := 0.22  ## a common item stays plain
const _GLOW_TOP := 0.3  ## share of the glow left at the top
const _MIN_CUT := 3.0
const _CUT_RATIO := 0.07
const _NAME_SIZE_RATIO := 0.2
const _NAME_MIN_SIZE := 10
const _NAME_MAX_SIZE := 18

## Texture path -> Rect2 around what is drawn (no area: nothing is).
static var _drawn_areas: Dictionary = {}


## The colour of its rarity, bright enough for an outline on the night.
static func edge(item: ItemData) -> Color:
	return DesignTokens.on_dark(Constants.get_rarity_color(item.rarity))


## The tile behind an item: its rarity as a thick outline and a glow from the bottom.
static func draw_item_tile(on: CanvasItem, rect: Rect2, item: ItemData, edge_width: float = EDGE) -> void:
	draw_tile(on, rect, edge(item))
	var inside: Rect2 = rect.grow(-edge_width)
	draw_tile(on, inside, TILE_NIGHT)
	draw_glow(on, inside.grow(-1.0), inside, item)


## The part of the glow of `whole` that falls in `rect`.
static func draw_glow(on: CanvasItem, rect: Rect2, whole: Rect2, item: ItemData) -> void:
	var strength: float = _COMMON_GLOW if item.rarity == Enums.Rarity.COMMON else _GLOW
	var top: float = strength * _GLOW_TOP
	var from: float = lerpf(top, strength, (rect.position.y - whole.position.y) / whole.size.y)
	var to: float = lerpf(top, strength, (rect.end.y - whole.position.y) / whole.size.y)
	var color: Color = edge(item)
	on.draw_polygon(
		[rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)],
		[Color(color, from), Color(color, from), Color(color, to), Color(color, to)])


static func has_picture(item: ItemData) -> bool:
	return _drawn_area(item.icon).has_area()


## Rectangle with its four corners cut by one cube.
static func draw_tile(on: CanvasItem, rect: Rect2, color: Color) -> void:
	var cut: float = maxf(_MIN_CUT, minf(rect.size.x, rect.size.y) * _CUT_RATIO)
	on.draw_rect(Rect2(rect.position + Vector2(cut, 0), rect.size - Vector2(2 * cut, 0)), color)
	var side := Vector2(cut, rect.size.y - 2 * cut)
	on.draw_rect(Rect2(rect.position + Vector2(0, cut), side), color)
	on.draw_rect(Rect2(rect.position + Vector2(rect.size.x - cut, cut), side), color)


## The picture fitted in `rect`, turned by `quarter_turns`.
static func draw_picture(on: CanvasItem, item: ItemData, rect: Rect2, quarter_turns: int = 0) -> void:
	var area: Rect2 = _drawn_area(item.icon)
	if not area.has_area():
		_draw_name(on, item, rect)
		return
	var room: Vector2 = rect.size if quarter_turns % 2 == 0 else Vector2(rect.size.y, rect.size.x)
	var drawn: Vector2 = area.size * minf(room.x / area.size.x, room.y / area.size.y)
	on.draw_set_transform(rect.get_center(), quarter_turns * PI / 2.0)
	on.draw_texture_rect_region(item.icon, Rect2(-drawn / 2.0, drawn), area)
	on.draw_set_transform(Vector2.ZERO)


static func _draw_name(on: CanvasItem, item: ItemData, rect: Rect2) -> void:
	var font: Font = CampKit.READING
	var size: int = clampi(int(minf(rect.size.x, rect.size.y) * _NAME_SIZE_RATIO),
		_NAME_MIN_SIZE, _NAME_MAX_SIZE)
	var words: Vector2 = font.get_multiline_string_size(item.display_name,
		HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, size)
	var top: float = rect.position.y + maxf(0.0, (rect.size.y - words.y) / 2.0)
	var at := Vector2(rect.position.x, top + font.get_ascent(size))
	var lines: int = maxi(1, int(rect.size.y / font.get_height(size)))
	# the outline keeps it readable over the glow of a light rarity
	on.draw_multiline_string_outline(font, at, item.display_name, HORIZONTAL_ALIGNMENT_CENTER,
		rect.size.x, size, lines, _NAME_OUTLINE, DesignTokens.INK)
	on.draw_multiline_string(font, at, item.display_name, HORIZONTAL_ALIGNMENT_CENTER,
		rect.size.x, size, lines, DesignTokens.BONE)


static func _drawn_area(texture: Texture2D) -> Rect2:
	if texture == null:
		return Rect2()
	var key: String = texture.resource_path
	if _drawn_areas.has(key) and not key.is_empty():
		return _drawn_areas[key]
	var image: Image = texture.get_image()
	var area := Rect2(Vector2.ZERO, texture.get_size())
	if image:
		if image.is_compressed():
			image.decompress()
		area = Rect2(image.get_used_rect())
	_drawn_areas[key] = area
	return area
