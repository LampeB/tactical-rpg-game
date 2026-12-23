class_name ShopVisit
extends RefCounted
## One visit to a merchant (docs/shop-system.md): what is on the stall and at
## what price. What was sold during the visit stays on the stall and is bought
## back at the same price; what was bought is taken back at the price paid.

const _SLOT_META := "shop_slot_index"

var shop: ShopData
## On the stall, in order: sold during the visit (last one first), then the stock.
var goods: Array[ItemData] = []

var _sold: Dictionary = {}  ## ItemData -> gold the party got for it
var _paid: Dictionary = {}  ## ItemData -> gold the party paid for it


func _init(shop_data: ShopData) -> void:
	shop = shop_data
	for i in range(shop.stock.size()):
		if shop.stock[i] == null or GameManager.get_flag(_slot_flag(i)):
			continue
		# A copy: two equal items of the stock are then told apart.
		var good: ItemData = shop.stock[i].duplicate()
		good.set_meta(_SLOT_META, i)
		goods.append(good)


func get_buy_price(good: ItemData) -> int:
	return _sold[good] if _sold.has(good) else ShopSystem.get_buy_price(good, shop)


func get_sell_price(item: ItemData) -> int:
	return _paid[item] if _paid.has(item) else ShopSystem.get_sell_price(item, shop)


## Places on the stall of what was sold during the visit.
func list_sold() -> Dictionary:
	var places: Dictionary = {}
	for i in range(goods.size()):
		if _sold.has(goods[i]):
			places[i] = true
	return places


## Pays for a good already taken off the stall. False when the party is too poor.
func pay_for(good: ItemData) -> bool:
	var price: int = get_buy_price(good)
	if not GameManager.spend_gold(price):
		return false
	if not _sold.has(good):
		_paid[good] = price
		GameManager.set_flag(_slot_flag(good.get_meta(_SLOT_META)), true)
	return true


## Puts an item the party no longer has on the stall, and pays for it.
func take_in(item: ItemData) -> int:
	var price: int = get_sell_price(item)
	if _paid.has(item):
		_paid.erase(item)
		GameManager.set_flag(_slot_flag(item.get_meta(_SLOT_META)), false)
		goods.insert(_find_stock_place(item), item)
	else:
		_sold[item] = price
		goods.push_front(item)
	GameManager.add_gold(price)
	return price


## Where the good stood in the stock.
func _find_stock_place(good: ItemData) -> int:
	var slot: int = good.get_meta(_SLOT_META)
	for i in range(goods.size()):
		if not _sold.has(goods[i]) and goods[i].get_meta(_SLOT_META) > slot:
			return i
	return goods.size()


func _slot_flag(slot: int) -> String:
	return "shop_%s_slot_%d" % [shop.id, slot]
