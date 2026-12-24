extends CounterScreen
## What the party finds after a fight or in a room (docs/loot-and-economy.md): the
## inventory page with the spoils in place of the stash; in a dungeon they lie on the
## ground of the room.
## receive_data(): {"loot": items, "gold": already won, "source": "battle",
## "dungeon" or "chest", "title": optional name of the find}.

const _PageScene := preload("res://scenes/inventory/counter/loot_panel.tscn")
const _HINTS := "Enter  take and go     Right click  leave it here     Drag  move (R  turn)     " \
	+ "Double click  best place     F  find     Tab  spoils, stash"
const _GROUND_HINTS := "Double click  take, or leave here     Drag  move (R  turn)     " \
	+ "Right click  use     F  find     Enter  go on"
const _TITLES := {"battle": "Victory!", "chest": "Chest"}

var _from_battle: bool = false
var _gold_won: int = 0


func _make_page() -> Control:
	var page: Control = _PageScene.instantiate()
	page.departed.connect(_on_departed)
	return page


func receive_data(data: Dictionary) -> void:
	var source: String = data.get("source", "battle")
	var found: Array = data.get("loot", [])
	_from_battle = source == "battle"
	_gold_won = data.get("gold", 0)
	_page.open_haul(LootHaul.new(found))
	_refresh_gold()
	_open(data.get("title", _TITLES.get(source, "Spoils")),
		_GROUND_HINTS if GameManager.party.is_stash_closed else _HINTS, CampStage.SPOILS)
	AudioManager.play_sfx("chest_open")
	DebugLogger.log_info("Received %d loot items" % found.size(), "Loot")
	# The screen is up: dungeon_world.gd puts its camera back behind it.
	EventBus.loot_screen_shown.emit()


func _on_greeted() -> void:
	super()
	if _gold_won > 0:
		CampKit.pop(_gold, 1.5)


func _on_shown() -> void:
	if GameManager.party.is_stash_closed:  # it tells the rule of the dungeons
		TutorialManager.show_tutorial("first_loot")


func _refresh_gold() -> void:
	super()
	if _gold_won > 0:
		_gold.text += "  (+%d)" % _gold_won


## Everything kept goes with the party, whichever way they leave.
func _leave() -> void:
	_page.depart()


func _on_departed() -> void:
	AudioManager.play_sfx("menu_close")
	EventBus.loot_screen_closed.emit()
	SceneManager.pop_scene({"from_battle": true, "victory": true} if _from_battle else {})
