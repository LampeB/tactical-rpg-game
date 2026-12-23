extends RefCounted
## The sign of a passive on the map: what it improves, drawn with cubes.

const _SIDE := 7
const _BY_STAT := {
	Enums.Stat.MAX_HP: ".##.##. ####### ####### ####### .#####. ..###.. ...#...",
	Enums.Stat.MAX_MP: "...#... ..###.. ..###.. .#####. .#####. .#####. ..###..",
	Enums.Stat.SPEED: "#..#... ##.##.. .##.##. ..##.## .##.##. ##.##.. #..#...",
	Enums.Stat.LUCK: ".##.##. ###.### .#####. ...#... .#####. ###.### .##.##.",
	Enums.Stat.PHYSICAL_ATTACK: ".....## ....### ...###. #.###.. ####... .##.... #.##...",
	Enums.Stat.PHYSICAL_DEFENSE: "####### ####### ####### ####### .#####. ..###.. ...#...",
	Enums.Stat.MAGICAL_ATTACK: "...#... ...#... ..###.. ####### ..###.. ...#... ...#...",
	Enums.Stat.MAGICAL_DEFENSE: "####### #.....# #..#..# #.###.# .#.#.#. ..#.#.. ...#...",
	Enums.Stat.CRITICAL_RATE: "..###.. .#...#. #..#..# #.###.# #..#..# .#...#. ..###..",
	Enums.Stat.CRITICAL_DAMAGE: "#.....# ##...## .##.##. ..###.. .##.##. ##...## #.....#",
}
const _BY_EFFECT := {
	PassiveEffects.THORNS: "#..#..# #..#..# ##.#.## ####### ####### .#####. ..###..",
	PassiveEffects.LIFESTEAL_5: "####### ####### ##...## ##...## ##...## .#...#. .#...#.",
	PassiveEffects.START_SHIELD: "####### ###.### ##...## ###.### .#####. ..###.. ...#...",
	PassiveEffects.COUNTER_ATTACK: "..#.... .##.... ######. .##...# ..#...# ......# ..####.",
	PassiveEffects.MANA_REGEN: "...#... ..###.. ..###.. ##.#.## ##...## ###.### ..###..",
	PassiveEffects.FIRST_STRIKE: "....##. ...##.. ..##... .#####. ...##.. ..##... .##....",
	PassiveEffects.EVASION: ".####.. ....##. ######. ....... #####.. ....##. ..###..",
	PassiveEffects.DOUBLE_GOLD: ".###... #####.. #####.. .###.## ...#### ...#### ....##.",
}
const _OTHER := "...#... ..###.. .#####. ####### .#####. ..###.. ...#..."


static func has_own(node: PassiveNodeData) -> bool:
	return _pattern_of(node) != _OTHER


## Draws the sign in the middle of `rect`, on whole pixels.
static func draw(canvas: CanvasItem, node: PassiveNodeData, rect: Rect2, color: Color) -> void:
	var cube: float = maxf(floorf(rect.size.x / _SIDE), 1.0)
	var corner: Vector2 = (rect.get_center() - Vector2.ONE * cube * _SIDE / 2.0).round()
	var rows: PackedStringArray = _pattern_of(node).split(" ")
	for y in range(_SIDE):
		for x in range(_SIDE):
			if rows[y][x] == "#":
				canvas.draw_rect(Rect2(corner + Vector2(x, y) * cube, Vector2.ONE * cube), color)


static func _pattern_of(node: PassiveNodeData) -> String:
	if not node.special_effect_id.is_empty():
		return _BY_EFFECT.get(node.special_effect_id, _OTHER)
	if node.stat_modifiers.is_empty():
		return _OTHER
	return _BY_STAT.get(node.stat_modifiers[0].stat, _OTHER)
