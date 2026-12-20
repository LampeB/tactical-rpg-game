extends GutTest
## Unit tests for ShopSystem pricing logic.
## ShopSystem is fully stateless — no autoload or scene dependency.
## All tests construct ItemData and ShopData inline.


func _make_item(id: String, base_price: int) -> ItemData:
	var item := ItemData.new()
	item.id = id
	item.base_price = base_price
	return item


func _make_shop(buy_mult: float = 1.0, sell_mult: float = 0.5) -> ShopData:
	var shop := ShopData.new()
	shop.buy_multiplier = buy_mult
	shop.sell_multiplier = sell_mult
	return shop


# === get_buy_price ===

func test_buy_price_null_shop_returns_base_price() -> void:
	var item := _make_item("sword_common", 100)
	assert_eq(ShopSystem.get_buy_price(item, null), 100)


func test_buy_price_default_multiplier_equals_base_price() -> void:
	var item := _make_item("sword_common", 100)
	assert_eq(ShopSystem.get_buy_price(item, _make_shop(1.0)), 100)


func test_buy_price_two_times_multiplier_doubles_price() -> void:
	var item := _make_item("sword_common", 50)
	assert_eq(ShopSystem.get_buy_price(item, _make_shop(2.0)), 100)


func test_buy_price_uses_price_override_when_present() -> void:
	var item := _make_item("sword_common", 100)
	var shop := _make_shop(1.0)
	shop.price_overrides["sword_common"] = 200
	assert_eq(ShopSystem.get_buy_price(item, shop), 200)


func test_buy_price_applies_multiplier_to_override() -> void:
	var item := _make_item("sword_common", 100)
	var shop := _make_shop(2.0)
	shop.price_overrides["sword_common"] = 60
	# roundi(60 * 2.0) = 120
	assert_eq(ShopSystem.get_buy_price(item, shop), 120)


func test_buy_price_override_for_other_item_does_not_affect_this_item() -> void:
	var item := _make_item("bow_common", 80)
	var shop := _make_shop(1.0)
	shop.price_overrides["sword_common"] = 999
	assert_eq(ShopSystem.get_buy_price(item, shop), 80,
		"Override keyed to a different item id must not affect this item")


func test_buy_price_rounds_fractional_result_to_nearest_int() -> void:
	# 10 * 1.3 = 13.0 → 13
	var item := _make_item("gem", 10)
	assert_eq(ShopSystem.get_buy_price(item, _make_shop(1.3)), 13)


# === get_sell_price ===

func test_sell_price_null_shop_returns_base_price() -> void:
	var item := _make_item("sword_common", 100)
	assert_eq(ShopSystem.get_sell_price(item, null), 100)


func test_sell_price_half_multiplier_halves_base_price() -> void:
	var item := _make_item("sword_common", 100)
	assert_eq(ShopSystem.get_sell_price(item, _make_shop(1.0, 0.5)), 50)


func test_sell_price_ignores_price_overrides() -> void:
	# price_overrides only affect buy price; sell uses item.base_price directly.
	var item := _make_item("sword_common", 100)
	var shop := _make_shop(1.0, 0.5)
	shop.price_overrides["sword_common"] = 999
	assert_eq(ShopSystem.get_sell_price(item, shop), 50,
		"Sell price must use item.base_price, not price_overrides")


func test_sell_price_rounds_fractional_result_to_nearest_int() -> void:
	# 10 * 0.3 = 3.0 → 3
	var item := _make_item("gem", 10)
	assert_eq(ShopSystem.get_sell_price(item, _make_shop(1.0, 0.3)), 3)


func test_sell_price_zero_multiplier_yields_zero() -> void:
	var item := _make_item("junk", 100)
	assert_eq(ShopSystem.get_sell_price(item, _make_shop(1.0, 0.0)), 0)
