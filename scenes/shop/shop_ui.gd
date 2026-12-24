extends CounterScreen
## At a merchant's (docs/shop-system.md): the inventory page with their stall in
## place of the stash. receive_data(): {"shop_id": file name in data/shops}.

const _PageScene := preload("res://scenes/inventory/counter/shop_panel.tscn")


func _make_page() -> Control:
	var page: Control = _PageScene.instantiate()
	page.traded.connect(_celebrate_trade)
	return page


func receive_data(data: Dictionary) -> void:
	var path: String = "res://data/shops/%s.tres" % data.get("shop_id", "")
	var shop: ShopData = load(path) as ShopData if ResourceLoader.exists(path) else null
	if shop == null:
		DebugLogger.log_warn("Shop not found: %s" % path, "Shop")
		SceneManager.pop_scene()
		return
	_page.open_visit(ShopVisit.new(shop))
	_open(shop.display_name, "Drag  move, buy or sell (R  turn)     Double click  buy or sell     "
		+ "F  find     Tab  stall, " + _page.get_store_word(), CampStage.MERCHANT)
	AudioManager.play_music("town_shop")


func _on_shown() -> void:
	TutorialManager.show_tutorial("first_shop")
