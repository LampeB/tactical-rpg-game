extends VBoxContainer
## What a hero wears: one marker per armour slot, then hands and rings in use.

const MAX_RINGS := 10
const _ARMOR_SLOTS: Array[Array] = [
	["Helmet", Enums.EquipmentCategory.HELMET],
	["Chest", Enums.EquipmentCategory.CHESTPLATE],
	["Gloves", Enums.EquipmentCategory.GLOVES],
	["Legs", Enums.EquipmentCategory.LEGS],
	["Boots", Enums.EquipmentCategory.BOOTS],
	["Necklace", Enums.EquipmentCategory.NECKLACE],
]


var _inventory: GridInventory = null


func setup(inventory: GridInventory) -> void:
	_inventory = inventory
	refresh()


func refresh() -> void:
	if _inventory == null:
		return
	for child in get_children():
		child.queue_free()
	add_theme_constant_override("separation", 3)
	var worn: Dictionary = _inventory.get_equipped_armor_slots()
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("v_separation", 3)
	add_child(grid)
	for i in range(_ARMOR_SLOTS.size()):
		grid.add_child(UiKit.slot_marker(_ARMOR_SLOTS[i][0], worn.has(_ARMOR_SLOTS[i][1])))
	var counts: HBoxContainer = UiKit.hbox(DesignTokens.GAP_XL)
	add_child(counts)
	for row in [
		UiKit.stat_row("Hands", "%d / %d" % [_inventory.get_used_hand_slots(), _inventory.get_available_hand_slots()]),
		UiKit.stat_row("Rings", "%d / %d" % [_count_rings(_inventory), MAX_RINGS]),
	]:
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		counts.add_child(row)


func _count_rings(inventory: GridInventory) -> int:
	var count: int = 0
	for i in range(inventory.placed_items.size()):
		var item: ItemData = inventory.placed_items[i].item_data
		if item.item_type == Enums.ItemType.PASSIVE_GEAR and item.armor_slot == Enums.EquipmentCategory.RING:
			count += 1
	return count
