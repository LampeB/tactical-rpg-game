extends GutTest
## The pictures of the items the alpha gives match their backpack shape
## (docs/decisions/2026-12-24-weapon-pictures-and-shapes.md, 2026-12-25-gear-pictures.md).

const PIXELS_PER_CELL := 24
const FILLED := 0.1  ## share of a cell that is drawn, at least
const SEEN := 0.5  ## alpha: the frame of a picture has two nearly invisible corners
const FOLDERS: Array[String] = ["weapons", "armor", "modifiers", "consumables"]
const ENDS: Array[String] = ["", "_common", "_uncommon", "_rare", "_elite", "_superior", "_epic",
	"_legendary", "_ascended", "_unique", "_t1", "_t2", "_t3", "_t4"]
## Picture -> number of item files that show it.
const FAMILIES: Dictionary[String, int] = {
	"sword": 6, "sword_lshaped": 6, "dagger": 6, "dagger_lshaped": 6, "dagger_snake_fang": 6,
	"mace": 6, "axe": 6, "bow": 6, "bow_frostbow": 6, "staff": 6, "staff_long": 6, "shield": 6,
	"fire_gem": 6, "ice_gem": 6, "thunder_gem": 6, "poison_gem": 6, "power_gem": 5, "swift_gem": 6,
	"mystic_gem": 5, "precision_gem": 6, "devastation_gem": 5, "vampiric_gem": 5, "ripple_gem": 6,
	"megummy_gem": 6, "potion": 6, "jewelers_orb": 4, "tailors_needle": 4, "whetstone": 4,
	"spatial_rune": 6, "cloth_helmet": 9, "leather_helmet": 9, "cloth_chestplate": 9,
	"leather_chestplate": 9, "chain_chestplate": 8, "cloth_gloves": 9, "leather_gloves": 9,
	"cloth_legs": 9, "leather_legs": 9, "cloth_boots": 9, "leather_boots": 9,
}


func test_every_rarity_of_an_item_has_the_same_picture_and_cells() -> void:
	for family: String in FAMILIES:
		var items: Array[ItemData] = _items_of(family)
		assert_eq(items.size(), FAMILIES[family], family)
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
	for folder: String in FOLDERS:
		for end: String in ENDS:
			var path: String = "res://data/items/%s/%s%s.tres" % [folder, family, end]
			if ResourceLoader.exists(path):
				items.append(load(path))
	return items


func _drawn_share(image: Image, cell: Vector2i) -> float:
	var seen: int = 0
	for x in PIXELS_PER_CELL:
		for y in PIXELS_PER_CELL:
			if image.get_pixelv(cell * PIXELS_PER_CELL + Vector2i(x, y)).a > SEEN:
				seen += 1
	return float(seen) / (PIXELS_PER_CELL * PIXELS_PER_CELL)
