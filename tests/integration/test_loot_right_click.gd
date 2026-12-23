extends GutTest
## Loot screen: a right click on the stash turns the item in hand, or uses the
## item under the cursor when the hand is empty.

var _loot: Control


func before_each() -> void:
	GameManager.new_game()
	GameManager.set_flag("tutorial_first_loot", true)
	_loot = load("res://scenes/loot/loot.tscn").instantiate()
	add_child_autofree(_loot)


func test_with_an_item_in_hand_it_turns_and_uses_nothing() -> void:
	var blueprint := ItemData.new()
	blueprint.id = "test_blueprint"
	blueprint.item_type = Enums.ItemType.BLUEPRINT
	_loot._dragged_item = ItemDatabase.get_item("sword_common")
	_loot._drag_state = _loot.DragState.DRAGGING
	_loot._drag_preview.setup(_loot._dragged_item, 0)
	_loot._on_stash_item_use_requested(blueprint, 0)
	assert_eq(_loot._drag_rotation, 1)
	assert_false(GameManager.has_flag("test_blueprint"))
	_loot._drag_state = _loot.DragState.IDLE
