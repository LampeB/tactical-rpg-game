extends GutTest
## The pictures of the alpha weapons match their backpack shape
## (docs/decisions/2026-12-24-weapon-pictures-and-shapes.md).

const PIXELS_PER_CELL := 24
const RARITIES := 6  ## item files per weapon
const FILLED := 0.1  ## share of a cell that is drawn, at least
const SEEN := 0.5  ## alpha: the frame of a picture has two nearly invisible corners
const FAMILIES: Array[String] = ["sword", "sword_lshaped", "dagger", "dagger_lshaped", "dagger_snake_fang",
	"mace", "axe", "bow", "bow_frostbow", "staff", "staff_long", "shield"]


func test_every_rarity_of_a_weapon_has_the_same_picture_and_cells() -> void:
	for family: String in FAMILIES:
		var items: Array[ItemData] = _items_of(family)
		assert_eq(items.size(), RARITIES, family)
		for item: ItemData in items:
			assert_eq(item.icon.resource_path, "res://assets/sprites/items/%s.png" % family, item.id)
			assert_eq(item.shape.resource_path, items[0].shape.resource_path, item.id)


func test_a_picture_fills_the_cells_of_its_shape_and_no_other() -> void:
	for family: String in FAMILIES:
		var item: ItemData = _items_of(family)[0]
		var image: Image = item.icon.get_image()
		var cells := Vector2i(item.shape.get_width(), item.shape.get_height())
		assert_eq(image.get_size(), cells * PIXELS_PER_CELL, family)
		if item.shape.cells.size() < cells.x * cells.y:
			assert_eq(image.get_used_rect().size, image.get_size(), "%s keeps its frame" % family)
		for x in cells.x:
			for y in cells.y:
				var cell := Vector2i(x, y)
				var drawn: float = _drawn_share(image, cell)
				if cell in item.shape.cells:
					assert_gt(drawn, FILLED, "%s, cell %s" % [family, cell])
				else:
					assert_eq(drawn, 0.0, "%s, cell %s" % [family, cell])


## Two weapons that overlap in a save, as after a change of shape.
func test_a_weapon_that_no_longer_fits_in_a_save_goes_to_the_stash() -> void:
	GameManager.new_game()
	var data: Dictionary = SaveManager._serialize()
	var stash_before: int = GameManager.party.stash.size()
	var hero: String = data["grid_inventories"].keys()[0]
	var bag: GridInventory = GameManager.party.grid_inventories[hero]
	bag.clear()
	var axe: ItemData = ItemDatabase.get_item("axe_common")
	var place: Dictionary = ItemPlacer.find_best(bag, axe)
	var entry := {"item_id": "axe_common", "x": place["pos"].x, "y": place["pos"].y,
		"rotation": place["rotation"], "rarity": axe.rarity}
	data["grid_inventories"][hero] = [entry, entry.duplicate()]
	SaveManager._deserialize(JSON.parse_string(JSON.stringify(data)))
	assert_eq(GameManager.party.grid_inventories[hero].get_all_placed_items().size(), 1)
	assert_eq(GameManager.party.stash.size(), stash_before + 1)


func _items_of(family: String) -> Array[ItemData]:
	var items: Array[ItemData] = []
	for rarity: String in ["", "_common", "_uncommon", "_rare", "_elite", "_superior", "_epic",
			"_legendary", "_ascended", "_unique"]:
		if ResourceLoader.exists("res://data/items/weapons/%s%s.tres" % [family, rarity]):
			items.append(load("res://data/items/weapons/%s%s.tres" % [family, rarity]))
	return items


func _drawn_share(image: Image, cell: Vector2i) -> float:
	var seen: int = 0
	for x in PIXELS_PER_CELL:
		for y in PIXELS_PER_CELL:
			if image.get_pixelv(cell * PIXELS_PER_CELL + Vector2i(x, y)).a > SEEN:
				seen += 1
	return float(seen) / (PIXELS_PER_CELL * PIXELS_PER_CELL)
