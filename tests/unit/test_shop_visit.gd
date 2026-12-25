extends GutTest
## Prices and stock during one visit to a merchant.

var _shop: ShopData
var _visit: ShopVisit


func before_each() -> void:
	GameManager.new_game()
	GameManager.gold = 1000
	_shop = ShopData.new()
	_shop.id = "test_shop"
	_shop.sell_multiplier = 0.5
	_shop.stock = [_make_item("sword", 100), _make_item("potion", 20), _make_item("potion", 20)]
	_visit = ShopVisit.new(_shop)


func _make_item(id: String, price: int) -> ItemData:
	var item := ItemData.new()
	item.id = id
	item.base_price = price
	return item


## Takes a good off the stall and pays for it, as the screen does.
func _buy(index: int) -> ItemData:
	var good: ItemData = _visit.goods[index]
	_visit.goods.remove_at(index)
	assert_true(_visit.pay_for(good))
	return good


func _list_ids(visit: ShopVisit) -> Array:
	return visit.goods.map(func(good: ItemData) -> String: return good.id)


func test_what_is_bought_stays_gone_on_the_next_visit() -> void:
	_buy(1)
	assert_eq(GameManager.gold, 980)
	assert_eq(_list_ids(ShopVisit.new(_shop)), ["sword", "potion"])


func test_what_was_just_bought_is_taken_back_at_its_price_and_place() -> void:
	var sword: ItemData = _buy(0)
	assert_eq(_visit.take_in(sword), 100)
	assert_eq(GameManager.gold, 1000)
	assert_eq(_list_ids(_visit), ["sword", "potion", "potion"])
	assert_eq(ShopVisit.new(_shop).goods.size(), 3)
	assert_true(_visit.list_sold().is_empty())


func test_a_good_from_the_middle_of_the_stall_goes_back_there() -> void:
	_shop.stock = [_make_item("sword", 100), _make_item("bow", 50), _make_item("potion", 20)]
	_visit = ShopVisit.new(_shop)
	_visit.take_in(_buy(1))
	assert_eq(_list_ids(_visit), ["sword", "bow", "potion"])


func test_what_is_sold_is_bought_back_at_the_same_price() -> void:
	var axe: ItemData = _make_item("axe", 60)
	assert_eq(_visit.take_in(axe), 30)
	assert_eq(_visit.goods[0], axe)
	assert_eq(_visit.list_sold(), {0: true})
	assert_eq(_visit.get_buy_price(axe), 30)
	_buy(0)
	assert_eq(GameManager.gold, 1000)
	assert_eq(_visit.get_sell_price(axe), 30)


## An item of an earlier visit still knows its place in the stock: selling and
## buying it back must not put it in the stock again.
func test_a_good_of_an_earlier_visit_never_refills_the_stock() -> void:
	var sword: ItemData = _buy(0)
	_visit = ShopVisit.new(_shop)
	for _i in range(2):
		assert_eq(_visit.take_in(sword), 50)
		_buy(0)
	_visit.take_in(sword)
	assert_eq(_list_ids(ShopVisit.new(_shop)), ["potion", "potion"])
	assert_eq(GameManager.gold, 950)


func test_a_poor_party_pays_nothing() -> void:
	GameManager.gold = 99
	assert_false(_visit.pay_for(_visit.goods[0]))
	assert_eq(GameManager.gold, 99)
	assert_eq(ShopVisit.new(_shop).goods.size(), 3)


func test_no_merchant_sells_a_spatial_rune() -> void:
	var shops: Array = ShopDatabase.get_all_shops()
	assert_gt(shops.size(), 0)
	for i in range(shops.size()):
		var shop: ShopData = shops[i]
		for item in shop.stock:
			assert_false(item.id.begins_with(Constants.SPATIAL_RUNE_ITEM_ID), shop.id)
