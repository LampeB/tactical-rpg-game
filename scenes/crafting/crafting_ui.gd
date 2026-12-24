extends CounterScreen
## At the smith's (docs/crafting-system.md): the inventory page with the workbench
## in place of the stash. receive_data(): {"station_id": file name in data/crafting}.

const _PageScene := preload("res://scenes/inventory/counter/forge_panel.tscn")
const _FORGE_SPARKS := 110


func _make_page() -> Control:
	var page: Control = _PageScene.instantiate()
	page.forged.connect(_on_forged)
	return page


func receive_data(data: Dictionary) -> void:
	var path: String = "res://data/crafting/%s.tres" % data.get("station_id", "")
	var station: CraftingStationData = load(path) as CraftingStationData \
		if ResourceLoader.exists(path) else null
	if station == null:
		DebugLogger.log_warn("Station not found: %s" % path, "Crafting")
		SceneManager.pop_scene()
		return
	_page.open_station(station)
	_open(station.display_name, "Up / Down  recipe     Enter  forge     Drag  move (R  turn)     "
		+ "Double click  best place     F  find     Tab  workbench, " + _page.get_store_word(), CampStage.SMITH)


func _on_forged(at: Vector2) -> void:
	_stage.flare()
	_stage.strike(_character_id)
	_sparks.spray(at, _FORGE_SPARKS, Vector2(420, -420))
