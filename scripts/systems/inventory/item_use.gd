class_name ItemUse
extends RefCounted
## Uses an item outside combat (right click in the inventory).


## True when a right click does something with this item.
static func can_use(item: ItemData) -> bool:
	return item.item_type == Enums.ItemType.BLUEPRINT \
		or (item.item_type == Enums.ItemType.CONSUMABLE and item.use_skill != null)


## Applies the item to a hero and returns what to tell the player. `used` is
## false in the result when nothing happened: the caller then keeps the item.
static func use_on(item: ItemData, character_id: String) -> Dictionary:
	if item.item_type == Enums.ItemType.BLUEPRINT:
		if GameManager.has_flag(item.id):
			return {"used": false, "message": "You already know this blueprint"}
		GameManager.set_flag(item.id, true)
		return {"used": true, "message": "New blueprint learned: %s" % item.display_name}
	return _heal(item, character_id)


static func _heal(item: ItemData, character_id: String) -> Dictionary:
	var party: Party = GameManager.party
	var hero: CharacterData = party.roster[character_id]
	var tree: PassiveTreeData = PassiveTreeDatabase.get_passive_tree()
	var max_hp: int = party.get_max_hp(character_id, tree)
	var before: int = party.get_current_hp(character_id)
	if before <= 0:
		return {"used": false, "message": "%s is down: only the doctor can help" % hero.display_name}
	if before >= max_hp:
		return {"used": false, "message": "%s is not hurt" % hero.display_name}
	var amount: int = DamageCalculator.calculate_healing(
		item.use_skill.heal_amount, item.use_skill.heal_percent, max_hp)
	if amount <= 0:
		return {"used": false, "message": "Only useful in a fight"}
	party.heal_character(character_id, amount, 0, tree)
	return {"used": true, "message": "%s recovers %d HP" % [
		hero.display_name, party.get_current_hp(character_id) - before]}
