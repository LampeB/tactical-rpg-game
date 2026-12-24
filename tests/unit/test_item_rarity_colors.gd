extends GutTest
## Rarity is read from the colour of a tile: the nine must not look alike
## (docs/ui-style.md, "Items").

const _LEAST_APART := 0.25  ## distance between two colours in RGB


func after_each() -> void:
	Constants.colorblind_palette = false


func _edge_of(rarity: Enums.Rarity) -> Color:
	var item := ItemData.new()
	item.rarity = rarity
	return ItemArt.edge(item)


func _assert_none_alike() -> void:
	var rarities: Array = Enums.Rarity.values()
	for i in range(rarities.size()):
		for j in range(i + 1, rarities.size()):
			var a: Color = _edge_of(rarities[i])
			var b: Color = _edge_of(rarities[j])
			var apart: float = Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()
			assert_gt(apart, _LEAST_APART, "%s and %s" % [
				Constants.RARITY_NAMES[rarities[i]], Constants.RARITY_NAMES[rarities[j]]])


func test_no_two_rarities_look_alike() -> void:
	_assert_none_alike()


func test_no_two_rarities_look_alike_in_the_colorblind_palette() -> void:
	Constants.colorblind_palette = true
	_assert_none_alike()


func test_a_common_item_is_grey_in_both_palettes() -> void:
	for colorblind in [false, true]:
		Constants.colorblind_palette = colorblind
		assert_lt(_edge_of(Enums.Rarity.COMMON).s, 0.15)
