class_name FighterTile
extends Control
## Portrait of a fighter on a cut-corner tile of their colour.

const ENEMY_COLOR := Color("5e1c1c")
const _RIM := 3.0

var entity: CombatEntity
## Outline of the tile; transparent for none.
var rim: Color = Color.TRANSPARENT:
	set(value):
		rim = value
		queue_redraw()

var _face: Texture2D


func _init(fighter: CombatEntity, face: Texture2D, side: float) -> void:
	entity = fighter
	_face = face
	custom_minimum_size = Vector2(side, side)
	size = custom_minimum_size
	pivot_offset = size / 2.0


static func color_of(fighter: CombatEntity) -> Color:
	if fighter.is_player and fighter.character_data:
		return DesignTokens.hero_accent(fighter.character_data.id)
	return ENEMY_COLOR


func _draw() -> void:
	var tile := Rect2(Vector2.ZERO, size)
	if rim.a > 0.0:
		ItemArt.draw_tile(self, tile.grow(_RIM), rim)
	ItemArt.draw_tile(self, tile, color_of(entity).darkened(0.25))
	if _face:
		draw_texture_rect(_face, tile, false)
		return
	draw_string(CampKit.TITLE, Vector2(0, size.y * 0.72), entity.entity_name.left(1),
		HORIZONTAL_ALIGNMENT_CENTER, size.x, int(size.y * 0.6), DesignTokens.BONE)
