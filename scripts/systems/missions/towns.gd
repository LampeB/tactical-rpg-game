class_name Towns
extends RefCounted
## The towns, the one the party is in and those it can teleport to.
## See docs/hub-and-missions.md, "Towns". Both are story flags, so saves,
## a new game and a defeat in a dungeon handle them like the others.

const FIRST := "village"  ## where a new game starts

const _Loader := preload("res://scripts/utils/resource_loader_helper.gd")
const _DIR := "res://data/towns/"
const _CURRENT_FLAG := "current_town"
const _VISITED_FLAG := "town_%s_visited"

static var _towns: Dictionary = {}  # id -> TownData


## All towns, by name.
static func get_all() -> Array[TownData]:
	_load()
	var result: Array[TownData] = []
	result.assign(_towns.values())
	result.sort_custom(func(a: TownData, b: TownData) -> bool:
		return a.display_name < b.display_name)
	return result


## The town the party is in, or left from when it is in a dungeon.
static func get_current() -> TownData:
	_load()
	return _towns.get(GameManager.get_flag(_CURRENT_FLAG, FIRST), _towns[FIRST])


static func is_visited(town: TownData) -> bool:
	return town.id == FIRST or GameManager.has_flag(_VISITED_FLAG % town.id)


## What is missing before the first journey; empty when the town is open.
## A town already visited stays open.
static func get_lock_reason(town: TownData) -> String:
	if is_visited(town):
		return ""
	var missing: Array[String] = MissionDatabase.get_missing_missions(town.required_missions)
	return "" if missing.is_empty() else "Complete first: %s" % ", ".join(missing)


## The party stands in the town: called by the town's scene.
static func arrive(town_id: String) -> void:
	if GameManager.get_flag(_CURRENT_FLAG, FIRST) != town_id:
		GameManager.set_flag(_CURRENT_FLAG, town_id)
	if town_id != FIRST and not GameManager.has_flag(_VISITED_FLAG % town_id):
		GameManager.set_flag(_VISITED_FLAG % town_id)


## Goes to a town. The one the party leaves, kept under the departure table, is freed.
static func travel_to(town: TownData) -> void:
	SceneManager.clear_stack()
	SceneManager.replace_scene(town.scene_path, {"first_visit": not is_visited(town)})


static func _load() -> void:
	if _towns.is_empty():
		_towns = _Loader.load_dir(_DIR, "Towns")
