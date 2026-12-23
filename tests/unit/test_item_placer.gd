extends GutTest
## ItemPlacer (double click in the inventory) and ItemArt.

var _inventory: GridInventory


func before_each() -> void:
	var template := GridTemplate.new()
	template.width = 5
	template.height = 5
	_inventory = GridInventory.new(template)


func test_first_item_goes_in_a_corner() -> void:
	var place: Dictionary = ItemPlacer.find_best(_inventory, ItemDatabase.get_item("sword_common"))
	var pos: Vector2i = place["pos"]
	assert_true(pos.x in [0, 4] or pos.y in [0, 4])
	assert_true(_inventory.can_place(ItemDatabase.get_item("sword_common"), pos, place["rotation"]))


func test_gem_goes_where_it_reaches_the_weapon() -> void:
	var sword: GridInventory.PlacedItem = _inventory.place_item(
		ItemDatabase.get_item("sword_common"), Vector2i(2, 1), 0)
	var gem: ItemData = _any_gem()
	var place: Dictionary = ItemPlacer.find_best(_inventory, gem)
	var placed: GridInventory.PlacedItem = _inventory.place_item(gem, place["pos"], place["rotation"])
	assert_has(_inventory.get_tools_affected_by(placed), sword)


func test_no_place_in_a_full_backpack_and_says_why() -> void:
	var sword: ItemData = ItemDatabase.get_item("sword_common")
	_inventory.grid_template.width = 1
	_inventory.grid_template.height = 1
	assert_eq(ItemPlacer.find_best(_inventory, sword), {})
	assert_eq(ItemPlacer.explain_refusal(_inventory, sword), "No room for it in the backpack")


func test_a_blank_icon_counts_as_no_picture() -> void:
	var item := ItemData.new()
	assert_false(ItemArt.has_picture(item))
	item.icon = ImageTexture.create_from_image(Image.create_empty(8, 8, false, Image.FORMAT_RGBA8))
	assert_false(ItemArt.has_picture(item))
	assert_true(ItemArt.has_picture(ItemDatabase.get_item("sword_common")))


func _any_gem() -> ItemData:
	for item in ItemDatabase.get_all_items():
		if item.item_type == Enums.ItemType.MODIFIER and not item.get_reach_cells(0).is_empty():
			return item
	return null
