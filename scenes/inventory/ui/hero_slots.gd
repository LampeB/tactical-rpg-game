extends Control
## What the hero can wear, on both sides of them on the inventory page: body
## slots on the left, hands and rings on the right. Taken slots show their item,
## free ones a hollow picture. Hovering a taken slot lights its item in the
## backpack; a click lists in the stash what fits the slot; the slots that take
## the item in hand light up.

## The cursor is on a taken slot (null: it left).
signal item_pointed(placed: GridInventory.PlacedItem)
## Asks the stash for what fits: item categories, empty to show everything.
signal fitting_requested(categories: Array)

## Body slots: [name, category, item whose picture stands for it].
const _BODY: Array[Array] = [
	["Head", Enums.EquipmentCategory.HELMET, "chain_helmet_rare"],
	["Neck", Enums.EquipmentCategory.NECKLACE, "gold_medallion_common"],
	["Torso", Enums.EquipmentCategory.CHESTPLATE, "cloth_chestplate_common"],
	["Gloves", Enums.EquipmentCategory.GLOVES, "leather_gloves_rare"],
	["Legs", Enums.EquipmentCategory.LEGS, "cloth_legs_common"],
	["Boots", Enums.EquipmentCategory.BOOTS, "leather_boots_common"],
]
const _HANDS: Array = [
	Enums.EquipmentCategory.SWORD, Enums.EquipmentCategory.MACE, Enums.EquipmentCategory.BOW,
	Enums.EquipmentCategory.STAFF, Enums.EquipmentCategory.DAGGER, Enums.EquipmentCategory.SHIELD,
	Enums.EquipmentCategory.AXE]
const _RINGS: Array = [Enums.EquipmentCategory.RING]
const _HAND_PICTURE := "sword_common"
const _RING_PICTURE := "diamond_ring_epic"
const _TOP := 132.0
const _TILE := 62.0
const _STEP := 74.0
const _HANDS_RIGHT := 676.0
const _HANDS_ROOM := 360.0
const _RINGS_TOP := 540.0
const _RING_TILE := 26.0
const _RING_STEP := 30.0
const _TEXT_SIZE := 20


## A slot: one tile, and what it takes.
class SlotTile:
	extends Control

	const _OUTLINE := 3.0

	signal pointed(on: bool)
	signal clicked()

	var outline := Color.TRANSPARENT
	var taken: bool
	var takes_held: bool = false  ## the item in hand goes here

	func _init(shown: ItemData, is_taken: bool, side: float) -> void:
		taken = is_taken
		size = Vector2(side, side)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var tile := RecipeTile.new(shown, taken, side)
		tile.show_behind_parent = true
		add_child(tile)
		mouse_entered.connect(func() -> void: pointed.emit(true))
		mouse_exited.connect(func() -> void: pointed.emit(false))

	func _draw() -> void:
		if outline.a > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size).grow(-_OUTLINE / 2.0), outline, false, _OUTLINE)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			clicked.emit()


var _held: ItemData = null
var _listed: Array = []  ## categories the stash lists now


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows the slots of a backpack; `held` is the item in hand, or null.
func show_slots(inventory: GridInventory, held: ItemData) -> void:
	_held = held
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_add_body(inventory)
	_add_hands(inventory)
	_add_rings(inventory)


## True when the slot at this point of the screen takes the item in hand.
func takes_held_at(at: Vector2) -> bool:
	for child in get_children():
		if child is SlotTile and child.takes_held and child.get_global_rect().has_point(at):
			return true
	return false


## The stash no longer lists what fits a slot.
func forget_listed() -> void:
	_listed = []


func _add_body(inventory: GridInventory) -> void:
	var worn: Dictionary = inventory.get_equipped_armor_slots()
	for i in range(_BODY.size()):
		var category: Enums.EquipmentCategory = _BODY[i][1]
		var at := Vector2(CampKit.SCREEN_MARGIN, _TOP + i * _STEP)
		_add_tile(at, _TILE, worn.get(category), _BODY[i][2], [category])
		_add_text(_BODY[i][0], at + Vector2(_TILE + 10, 18))


## One tile per hand; a two-handed weapon takes two, dimmed in the second
## (only one with the help of a Plant Arm).
func _add_hands(inventory: GridInventory) -> void:
	var held_in: Array[GridInventory.PlacedItem] = []
	var held: Dictionary[GridInventory.PlacedItem, int] = inventory.get_held_items()
	for placed in held:
		for _hand in range(held[placed]):
			held_in.append(placed)
	var hands: int = inventory.get_available_hand_slots()
	_add_text("Hands %d / %d" % [held_in.size(), hands],
		Vector2(_HANDS_RIGHT, _TOP - 32), HORIZONTAL_ALIGNMENT_RIGHT)
	var tiles: int = maxi(hands, held_in.size())
	var step: float = minf(_STEP, _HANDS_ROOM / tiles)
	var side: float = minf(_TILE, step - 4.0)
	for i in range(tiles):
		var placed: GridInventory.PlacedItem = held_in[i] if i < held_in.size() else null
		var tile: SlotTile = _add_tile(Vector2(_HANDS_RIGHT - side, _TOP + i * step), side, placed,
			_HAND_PICTURE, _HANDS)
		if placed and i > 0 and held_in[i - 1] == placed:
			tile.modulate.a = 0.6


func _add_rings(inventory: GridInventory) -> void:
	var worn: Array[GridInventory.PlacedItem] = []
	for placed in inventory.get_all_placed_items():
		if placed.item_data.item_type == Enums.ItemType.PASSIVE_GEAR \
				and placed.item_data.armor_slot == Enums.EquipmentCategory.RING:
			worn.append(placed)
	_add_text("Rings %d / %d" % [worn.size(), GridInventory.MAX_RINGS],
		Vector2(_HANDS_RIGHT, _RINGS_TOP - 30), HORIZONTAL_ALIGNMENT_RIGHT)
	for i in range(GridInventory.MAX_RINGS):
		@warning_ignore("integer_division")
		var at := Vector2(_HANDS_RIGHT - _RING_TILE - (1 - i % 2) * _RING_STEP, _RINGS_TOP + i / 2 * _RING_STEP)
		_add_tile(at, _RING_TILE, worn[i] if i < worn.size() else null, _RING_PICTURE, _RINGS)


func _add_tile(at: Vector2, side: float, placed: GridInventory.PlacedItem, picture: String,
		categories: Array) -> SlotTile:
	var shown: ItemData = placed.item_data if placed else ItemDatabase.get_item(picture)
	if side < _TILE / 2.0 and not ItemArt.has_picture(shown):
		shown = ItemDatabase.get_item(picture)  # too small to write a name
	var tile := SlotTile.new(shown, placed != null, side)
	tile.position = at
	tile.takes_held = _held != null and get_slot_category(_held) in categories
	if tile.takes_held:
		tile.outline = DesignTokens.FLAME if placed == null else DesignTokens.FLAME_PALE
	elif _listed == categories:
		tile.outline = DesignTokens.FLAME_PALE
	tile.pointed.connect(_on_tile_pointed.bind(placed))
	tile.clicked.connect(_on_tile_clicked.bind(categories))
	add_child(tile)
	return tile


## The kind of slot an item takes, -1 for what is not worn (gems, potions).
static func get_slot_category(item: ItemData) -> int:
	if item.item_type == Enums.ItemType.PASSIVE_GEAR:
		return item.armor_slot
	if item.item_type == Enums.ItemType.ACTIVE_TOOL and item.hand_slots_required > 0:
		return item.category
	return -1


func _add_text(text: String, at: Vector2, side: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var label: Label = CampKit.label(text, _TEXT_SIZE, DesignTokens.BONE_DIM)
	label.add_theme_color_override("font_outline_color", DesignTokens.INK)
	label.add_theme_constant_override("outline_size", 6)
	add_child(label)
	label.position = at
	if side == HORIZONTAL_ALIGNMENT_RIGHT:
		label.position.x -= label.get_minimum_size().x


func _on_tile_pointed(on: bool, placed: GridInventory.PlacedItem) -> void:
	if placed or not on:
		item_pointed.emit(placed if on else null)


## A second click on the same slot shows the whole stash again.
func _on_tile_clicked(categories: Array) -> void:
	_listed = [] if _listed == categories else categories
	fitting_requested.emit(_listed)
