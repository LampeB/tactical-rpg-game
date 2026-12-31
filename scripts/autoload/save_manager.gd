extends Node
## Handles serialization/deserialization of game state to/from JSON.
## Supports 5 manual save slots + 1 auto-save slot, each with a ring-buffer history.

const SAVE_VERSION := 13  # +known_recipes
const MAX_SLOTS := 5
const MAX_HISTORY := 5
const AUTO_HISTORY := 3
const LEGACY_SAVE_PATH := "user://save.json"

## Folder of the saves; the tests use another one.
var saves_dir: String = "user://saves/"
var _playtime_accumulator: float = 0.0
var _is_tracking_playtime: bool = false


func _ready() -> void:
	@warning_ignore("return_value_discarded")
	DirAccess.make_dir_recursive_absolute(saves_dir)
	_migrate_legacy_save()
	DebugLogger.log_info("SaveManager ready", "SaveManager")


func _process(delta: float) -> void:
	if _is_tracking_playtime:
		_playtime_accumulator += delta


# === Public API ===

func start_playtime_tracking() -> void:
	_is_tracking_playtime = true

func stop_playtime_tracking() -> void:
	_is_tracking_playtime = false


## Save current game state to a manual slot (0-indexed).
func save_to_slot(slot_index: int) -> bool:
	if not GameManager.is_game_started:
		DebugLogger.log_warn("Cannot save — no game in progress", "SaveManager")
		return false
	return _save_to_dir(_slot_dir(slot_index), MAX_HISTORY)


## Save current game state to the auto-save slot.
func auto_save() -> bool:
	if not GameManager.is_game_started:
		return false
	return _save_to_dir(_auto_dir(), AUTO_HISTORY)


## Load from a manual slot. history_index -1 = latest; otherwise load that specific entry.
func load_from_slot(slot_index: int, history_index: int = -1) -> bool:
	return _load_from_dir(_slot_dir(slot_index), history_index)


## Load from the auto-save slot. history_index -1 = latest.
func load_auto_save(history_index: int = -1) -> bool:
	return _load_from_dir(_auto_dir(), history_index)


## Load the most recently saved file across all slots and the auto slot.
## Tries candidates in descending timestamp order, skipping any whose file is missing.
func load_most_recent() -> bool:
	var candidates: Array = _list_latest_saves()
	if candidates.is_empty():
		DebugLogger.log_warn("No saves found for load_most_recent", "SaveManager")
		return false

	for candidate in candidates:
		if _load_from_dir(candidate[1], -1):
			return true

	DebugLogger.log_warn("All save candidates failed to load in load_most_recent", "SaveManager")
	return false


## The act of the most recent save, 1 without any.
func get_last_act() -> int:
	var latest: Array = _list_latest_saves()
	return 1 if latest.is_empty() else int(latest[0][2])


## [timestamp, folder, act] of the last save of each slot and of the auto slot, the most
## recent first.
func _list_latest_saves() -> Array:
	var latest: Array = []
	var dirs: Array = range(MAX_SLOTS).map(_slot_dir)
	dirs.append(_auto_dir())
	for dir in dirs:
		var entries: Array = _read_meta(dir).get("entries", [])
		if not entries.is_empty():
			latest.append([entries[0].get("timestamp", ""), dir, entries[0].get("act", 1)])
	latest.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return latest


## Returns true if any save data exists (any slot or auto).
func has_any_save() -> bool:
	for i in range(MAX_SLOTS):
		var meta := _read_meta(_slot_dir(i))
		if not meta.is_empty() and meta.get("history_count", 0) > 0:
			return true
	var auto_meta := _read_meta(_auto_dir())
	return not auto_meta.is_empty() and auto_meta.get("history_count", 0) > 0


## Alias for backward compatibility.
func has_save() -> bool:
	return has_any_save()


## Returns metadata dict for a manual slot, or {} if empty.
func get_slot_meta(slot_index: int) -> Dictionary:
	return _read_meta(_slot_dir(slot_index))


## Returns array of MAX_SLOTS metadata dicts (empty dict {} for empty slots).
func get_all_slots_meta() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i in range(MAX_SLOTS):
		result.append(_read_meta(_slot_dir(i)))
	return result


## Returns metadata dict for the auto-save slot, or {} if empty.
func get_auto_save_meta() -> Dictionary:
	return _read_meta(_auto_dir())


## Deletes all save files for a manual slot. Returns true on success.
func delete_slot(slot_index: int) -> bool:
	var dir_path := _slot_dir(slot_index)
	var dir := DirAccess.open(dir_path)
	if not dir:
		return true  # Already empty
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir():
			dir.remove(fname)
		fname = dir.get_next()
	dir.list_dir_end()
	DebugLogger.log_info("Deleted slot %d" % slot_index, "SaveManager")
	return true


## Where the party is, for the list of saves: its mission or quest, or the town.
func _describe_place(run: Dictionary) -> String:
	if run.is_empty():
		return Towns.get_current().display_name
	var mission_id: String = str(run.get("mission_id", ""))
	var mission: MissionData = null if mission_id.is_empty() else MissionDatabase.get_mission(mission_id)
	if mission:
		return mission.display_name
	var quest: QuestData = QuestManager.get_quest(str(run.get("quest_id", "")))
	return quest.display_name if quest else "A dungeon"


# === Before a dungeon ===

## The whole game as a save would write it, without an open dungeon. A dungeon keeps it
## to give it back after a defeat (dungeon_world.gd).
func snapshot_game() -> Dictionary:
	# A copy: _serialize() shares some lists with the game that goes on.
	return _serialize({}).duplicate(true)


## Puts the game back as snapshot_game() found it. The time played goes on, and the
## tutorials read since stay read.
func restore_game(snapshot: Dictionary) -> void:
	var playtime: float = _playtime_accumulator
	var tutorials: Dictionary = {}
	for flag in GameManager.story_flags:
		if str(flag).begins_with(TutorialManager.FLAG_PREFIX):
			tutorials[flag] = GameManager.story_flags[flag]
	_deserialize(snapshot)
	_playtime_accumulator = playtime
	for flag in tutorials:
		GameManager.set_flag(flag, tutorials[flag])
	EventBus.game_loaded.emit()
	# The village stayed open behind the dungeon: its heroes show the gear they have again.
	EventBus.inventory_changed.emit("")


# === Path Helpers ===

func _slot_dir(slot_index: int) -> String:
	return saves_dir + "slot_%d/" % slot_index

func _auto_dir() -> String:
	return saves_dir + "auto/"

func _meta_path(dir: String) -> String:
	return dir + "meta.json"

func _save_path(dir: String, index: int) -> String:
	return dir + "save_%d.json" % index


# === Core Save/Load ===

func _save_to_dir(dir: String, max_history: int) -> bool:
	@warning_ignore("return_value_discarded")
	DirAccess.make_dir_recursive_absolute(dir)

	var meta := _read_meta(dir)
	if meta.is_empty():
		meta = {"current_index": -1, "history_count": 0, "entries": []}

	var new_index: int = (int(meta.get("current_index", -1)) + 1) % max_history
	var data := _serialize()

	if not _write_json(_save_path(dir, new_index), data):
		return false

	# Build and prepend metadata entry
	@warning_ignore("incompatible_ternary")
	var squad_names: Array[String] = GameManager.party.get_squad_display_names() if GameManager.party else []

	var entry := {
		"save_index": new_index,
		"timestamp": Time.get_datetime_string_from_system(),
		"playtime_seconds": _playtime_accumulator,
		"gold": GameManager.gold,
		"location": _describe_place(data["dungeon_run"]),
		"act": GameManager.get_act(),
		"squad_names": squad_names,
	}

	var entries: Array = meta.get("entries", [])
	entries.push_front(entry)
	if entries.size() > max_history:
		entries.resize(max_history)

	meta["current_index"] = new_index
	meta["history_count"] = mini(int(meta.get("history_count", 0)) + 1, max_history)
	meta["entries"] = entries

	_write_meta(dir, meta)
	EventBus.game_saved.emit()
	DebugLogger.log_info("Saved to %s — Gold: %d, Roster: %d, Stash: %d" % [
		dir, GameManager.gold, GameManager.party.roster.size(), GameManager.party.stash.size()
	], "SaveManager")
	return true


func _load_from_dir(dir: String, history_index: int) -> bool:
	var meta := _read_meta(dir)
	if meta.is_empty() or meta.get("history_count", 0) == 0:
		DebugLogger.log_warn("No save data in: %s" % dir, "SaveManager")
		return false

	# Resolve which save_N.json to load
	var file_index: int
	if history_index == -1:
		file_index = int(meta.get("current_index", 0))
	else:
		# history_index is an index into meta.entries (0 = newest)
		var entries: Array = meta.get("entries", [])
		if history_index >= entries.size():
			DebugLogger.log_warn("History index %d out of range (%d entries)" % [history_index, entries.size()], "SaveManager")
			return false
		file_index = int(entries[history_index].get("save_index", 0))

	var path := _save_path(dir, file_index)
	var data := _read_json(path)
	if data.is_empty():
		DebugLogger.log_warn("Failed to read save file: %s" % path, "SaveManager")
		return false

	if not _validate(data):
		return false

	_deserialize(data)
	EventBus.game_loaded.emit()
	DebugLogger.log_info("Loaded from %s (file index %d) — Gold: %d, Roster: %d, Stash: %d" % [
		dir, file_index, GameManager.gold, GameManager.party.roster.size(), GameManager.party.stash.size()
	], "SaveManager")
	return true


# === Meta I/O ===

func _read_meta(dir: String) -> Dictionary:
	var path := _meta_path(dir)
	if not FileAccess.file_exists(path):
		return {}
	return _read_json(path)

func _write_meta(dir: String, meta: Dictionary) -> void:
	_write_json(_meta_path(dir), meta)


# === JSON I/O ===

func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		DebugLogger.log_error("Failed to open for reading: %s" % path, "SaveManager")
		return {}
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		DebugLogger.log_error("Failed to parse JSON: %s — %s" % [path, json.get_error_message()], "SaveManager")
		return {}
	return json.data

func _write_json(path: String, data: Dictionary) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		DebugLogger.log_error("Failed to open for writing: %s" % path, "SaveManager")
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return true


# === Legacy Migration ===

func _migrate_legacy_save() -> void:
	if not FileAccess.file_exists(LEGACY_SAVE_PATH):
		return
	# Only migrate if no manual slot has data yet
	for i in range(MAX_SLOTS):
		var m := _read_meta(_slot_dir(i))
		if not m.is_empty() and m.get("history_count", 0) > 0:
			return  # Migration already done or slots already used

	DebugLogger.log_info("Migrating legacy save.json to slot_0", "SaveManager")
	var data := _read_json(LEGACY_SAVE_PATH)
	if data.is_empty() or not _validate(data):
		return

	var slot_dir := _slot_dir(0)
	@warning_ignore("return_value_discarded")
	DirAccess.make_dir_recursive_absolute(slot_dir)

	if not _write_json(_save_path(slot_dir, 0), data):
		return

	# Build metadata from legacy save data
	var squad_names: Array = []
	var squad_ids: Array = data.get("squad", [])
	for sid in squad_ids:
		var char_data: CharacterData = CharacterDatabase.get_character(str(sid))
		if char_data:
			squad_names.append(char_data.display_name)

	var meta := {
		"current_index": 0,
		"history_count": 1,
		"entries": [{
			"save_index": 0,
			"timestamp": data.get("save_timestamp", Time.get_datetime_string_from_system()),
			"playtime_seconds": data.get("playtime_seconds", 0.0),
			"gold": data.get("gold", 0),
			"location": "Overworld",
			"squad_names": squad_names,
		}]
	}
	_write_meta(slot_dir, meta)
	@warning_ignore("return_value_discarded")
	DirAccess.remove_absolute(LEGACY_SAVE_PATH)
	DebugLogger.log_info("Migration complete — old save.json removed", "SaveManager")


# === Serialization ===

## `dungeon_run`: the dungeon open when saving ({} in the hub); the hub reopens it on load.
func _serialize(dungeon_run: Dictionary = DungeonManager.snapshot_active_run()) -> Dictionary:
	var party: Party = GameManager.party
	var overworld_pos: Vector3 = _get_overworld_position()
	return {
		"version": SAVE_VERSION,
		"save_timestamp": Time.get_datetime_string_from_system(),
		"playtime_seconds": _playtime_accumulator,
		"gold": GameManager.gold,
		"story_flags": GameManager.story_flags.duplicate(),
		"completed_missions": Array(GameManager.completed_missions),
		"roster": _serialize_roster(party.roster),
		"squad": Array(party.squad),
		"stash": pack_items(party.stash),
		"grid_inventories": _serialize_grid_inventories(party.grid_inventories),
		"backpack_states": _serialize_backpack_states(party.backpack_states),
		"unlocked_passives": _serialize_passives(party.unlocked_passives),
		"known_recipes": party.known_recipes.duplicate(true),
		"character_vitals": party.character_vitals.duplicate(true),
		"overworld_position": {"x": overworld_pos.x, "y": overworld_pos.y, "z": overworld_pos.z},
		"player_step_count": GameManager.get_flag("player_step_count", 0),
		"location": GameManager.current_location_name,
		"map_id": GameManager.current_map_id,
		"dungeon_states": DungeonManager.serialize(),
		"quest_items": party.quest_items.duplicate(),
		"dungeon_run": dungeon_run,
	}


func _get_overworld_position() -> Vector3:
	## Reads the overworld position flag, handling both Vector2 (legacy) and Vector3.
	var saved: Variant = GameManager.get_flag("overworld_position", Vector3.ZERO)
	if saved is Vector3:
		return saved
	if saved is Vector2:
		return Vector3(saved.x / Constants.PIXEL_TO_WORLD, 0.0, saved.y / Constants.PIXEL_TO_WORLD)
	return Vector3.ZERO

## Restores saved base stats onto a freshly duplicated roster CharacterData.
## Missing keys keep the database defaults (forward/backward compatible).
func _apply_roster_stats(cd: CharacterData, entry: Dictionary) -> void:
	cd.max_hp           = int(entry.get("max_hp", cd.max_hp))
	cd.max_mp           = int(entry.get("max_mp", cd.max_mp))
	cd.speed            = int(entry.get("speed", cd.speed))
	cd.luck             = int(entry.get("luck", cd.luck))
	cd.physical_attack  = int(entry.get("physical_attack", cd.physical_attack))
	cd.physical_defense = int(entry.get("physical_defense", cd.physical_defense))
	cd.magical_attack   = int(entry.get("magical_attack", cd.magical_attack))
	cd.magical_defense  = int(entry.get("magical_defense", cd.magical_defense))


## Serializes roster entries with their base stats. Roster CharacterData are
## save-local duplicates whose stats can be permanently mutated (Deviled
## Bargain costs, future level-ups) — ids alone would lose those changes.
func _serialize_roster(roster: Dictionary) -> Array:
	var result: Array = []
	var ids: Array = roster.keys()
	for i in range(ids.size()):
		var cd: CharacterData = roster[ids[i]]
		result.append({
			"id": cd.id,
			"max_hp": cd.max_hp,
			"max_mp": cd.max_mp,
			"speed": cd.speed,
			"luck": cd.luck,
			"physical_attack": cd.physical_attack,
			"physical_defense": cd.physical_defense,
			"magical_attack": cd.magical_attack,
			"magical_defense": cd.magical_defense,
		})
	return result


## Items of a list as the save writes them; unpack_items() reads them back.
func pack_items(items: Array) -> Array:
	var result: Array = []
	for item in items:
		result.append({
			"item_id": item.id,
			"rarity": item.rarity,
		})
	return result


## An entry is {item_id, rarity}, or a bare id in older saves.
func unpack_items(data: Array) -> Array:
	var items: Array = []
	for entry in data:
		var item_id: String
		var saved_rarity: int
		if entry is String:
			item_id = str(entry)
			saved_rarity = -1
		else:
			item_id = str(entry.get("item_id", ""))
			saved_rarity = int(entry.get("rarity", -1))

		var item: ItemData = ItemDatabase.get_item(item_id)
		if not item:
			DebugLogger.log_warn("Saved item not found: %s" % item_id, "SaveManager")
			continue

		if saved_rarity >= 0:
			while item.rarity < saved_rarity:
				item = ItemUpgradeSystem.create_upgraded_item(item)
				if item.rarity == saved_rarity:
					break
				if item.rarity == Enums.Rarity.UNIQUE:
					break

		items.append(item)
	return items


func _serialize_grid_inventories(grids: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for character_id: String in grids:
		var grid: GridInventory = grids[character_id]
		var placements: Array = []
		for placed in grid.placed_items:
			placements.append({
				"item_id": placed.item_data.id,
				"x": placed.grid_position.x,
				"y": placed.grid_position.y,
				"rotation": placed.rotation,
				"rarity": placed.item_data.rarity,
			})
		result[character_id] = placements
	return result

func _serialize_passives(passives: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for character_id: String in passives:
		result[character_id] = Array(passives[character_id])
	return result

func _serialize_backpack_states(states: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for char_id: String in states:
		var s: Dictionary = states[char_id]
		var cells_raw: Array = []
		for cell in s.get("purchased_cells", []):
			var v: Vector2i = cell if cell is Vector2i else Vector2i(int(cell[0]), int(cell[1]))
			cells_raw.append([v.x, v.y])
		result[char_id] = {
			"tier": s.get("tier", 0),
			"purchased_cells": cells_raw,
		}
	return result


# === Deserialization ===

func _deserialize(data: Dictionary) -> void:
	_playtime_accumulator = data.get("playtime_seconds", 0.0)

	var party := _build_party(data)

	# Restore top-level state via GameManager's public API (no direct property writes)
	var flags: Dictionary = data.get("story_flags", {})
	var location: String = data.get("location", "Overworld")
	var map_id: String = data.get("map_id", "forest_clearing")
	GameManager.restore_game_state(party, int(data.get("gold", 0)), flags, location, map_id)

	# Mission completion list (added in SAVE_VERSION 9; default to empty for older saves).
	var saved_missions: Array = data.get("completed_missions", [])
	GameManager.completed_missions.clear()
	for m in saved_missions:
		GameManager.mark_mission_complete(str(m))

	# Restore overworld position and step count via setter API
	var pos_data: Dictionary = data.get("overworld_position", {})
	var save_version: int = int(data.get("version", 1))
	var overworld_pos: Vector3
	if save_version >= 6:
		# Version 6+: positions are 3D world coordinates
		overworld_pos = Vector3(pos_data.get("x", 0.0), pos_data.get("y", 0.0), pos_data.get("z", 0.0))
	else:
		# Version ≤5: positions are 2D pixel coordinates, convert to 3D
		var px: float = pos_data.get("x", 0.0)
		var py: float = pos_data.get("y", 0.0)
		overworld_pos = Vector3(px / Constants.PIXEL_TO_WORLD, 0.0, py / Constants.PIXEL_TO_WORLD)
	GameManager.set_flag("overworld_position", overworld_pos)

	var step_count: int = data.get("player_step_count", 0)
	GameManager.set_flag("player_step_count", step_count)

	DungeonManager.deserialize(data.get("dungeon_states", {}))
	# Dungeon run in progress (added in SAVE_VERSION 12; older saves have none).
	var dungeon_run = data.get("dungeon_run", {})
	DungeonManager.set_pending_run(dungeon_run if dungeon_run is Dictionary else {})

	# Restore quest items (added in SAVE_VERSION 11; default to empty for older saves).
	var saved_quest_items: Dictionary = data.get("quest_items", {})
	party.quest_items.clear()
	for item_id in saved_quest_items:
		party.quest_items[str(item_id)] = int(saved_quest_items[item_id])


## Reconstruct a Party from save data. Pure data transformation — no side effects.
func _build_party(data: Dictionary) -> Party:
	var party := Party.new()
	var save_ver: int = int(data.get("version", 1))

	# Backpack states must be restored BEFORE add_to_roster so the correct grid
	# template is used when each character's GridInventory is created.
	var bp_data: Dictionary = data.get("backpack_states", {})
	for char_id: String in bp_data:
		var s: Dictionary = bp_data[char_id]
		var cells: Array = []
		if save_ver >= 7:
			# Version 7+: purchased_cells are cumulative master-grid coords.
			for raw in s.get("purchased_cells", []):
				cells.append(Vector2i(int(raw[0]), int(raw[1])))
		# Version <=6: old per-tier coords are meaningless on the new master grid.
		# Keep tier but reset purchased_cells to empty.
		party.backpack_states[char_id] = {
			"tier": int(s.get("tier", 0)),
			"purchased_cells": cells,
		}

	# Roster entries are Dictionaries with per-character stats (current format)
	# or bare id Strings (legacy saves — stats fall back to database values).
	var roster_entries: Array = data.get("roster", [])
	for entry in roster_entries:
		var char_id: String = str(entry.get("id", "")) if entry is Dictionary else str(entry)
		var character: CharacterData = CharacterDatabase.get_character(char_id)
		if character:
			party.add_to_roster(character)  # stores a save-local duplicate
			if entry is Dictionary:
				_apply_roster_stats(party.roster[char_id], entry)
		else:
			DebugLogger.log_warn("Character not found: %s" % char_id, "SaveManager")

	var squad_ids: Array = data.get("squad", [])
	var typed_squad: Array[String] = []
	for sid in squad_ids:
		typed_squad.append(str(sid))
	party.squad = typed_squad

	party.stash = unpack_items(data.get("stash", []))

	var grid_data: Dictionary = data.get("grid_inventories", {})
	for char_id: String in grid_data:
		if not party.grid_inventories.has(char_id):
			DebugLogger.log_warn("No grid inventory for character: %s" % char_id, "SaveManager")
			continue
		var grid: GridInventory = party.grid_inventories[char_id]
		var placements: Array = grid_data[char_id]
		for entry in placements:
			var item: ItemData = ItemDatabase.get_item(str(entry.item_id))
			if not item:
				DebugLogger.log_warn("Grid item not found: %s" % str(entry.item_id), "SaveManager")
				continue

			var saved_rarity: int = int(entry.get("rarity", item.rarity))
			while item.rarity < saved_rarity:
				item = ItemUpgradeSystem.create_upgraded_item(item)
				if item.rarity == saved_rarity:
					break
				if item.rarity == Enums.Rarity.UNIQUE:
					break

			var pos := Vector2i(int(entry.x), int(entry.y))
			var rot := int(entry.rotation)
			var placed := grid.place_saved_item(item, pos, rot)
			if not placed:
				DebugLogger.log_warn("Failed to place %s at (%d,%d) rot %d for %s — moved to stash" % [
					str(entry.item_id), pos.x, pos.y, rot, char_id
				], "SaveManager")
				party.stash.append(item)

	var passives_data: Dictionary = data.get("unlocked_passives", {})
	for char_id: String in passives_data:
		var node_ids: Array = passives_data[char_id]
		var typed_ids: Array[String] = []
		for nid in node_ids:
			typed_ids.append(str(nid))
		party.unlocked_passives[char_id] = typed_ids

	# Known spell recipes (added in SAVE_VERSION 13). A hero also knows what their
	# backpack makes: that is all an older save tells.
	var recipes_data: Dictionary = data.get("known_recipes", {})
	for char_id: String in party.roster:
		var known: Array = []
		for skill_id in recipes_data.get(char_id, []):
			known.append(str(skill_id))
		party.known_recipes[char_id] = known
		party.learn_recipes(char_id)

	var vitals_data: Dictionary = data.get("character_vitals", {})
	var tree: PassiveTreeData = PassiveTreeDatabase.get_passive_tree()
	for char_id: String in vitals_data:
		var vitals: Dictionary = vitals_data[char_id]
		party.character_vitals[char_id] = {
			"current_hp": int(vitals.get("current_hp", 0)),
			"current_mp": int(vitals.get("current_mp", 0))
		}

	# Re-clamp loaded vitals against correct max (equipment-aware).
	# For saves before version 8 (pre-fix), if HP equals base max, assume full health.
	for char_id: String in vitals_data:
		if party.character_vitals.has(char_id) and party.roster.has(char_id):
			var loaded_hp: int = party.character_vitals[char_id].get("current_hp", 0)
			var loaded_mp: int = party.character_vitals[char_id].get("current_mp", 0)
			var max_hp: int = party.get_max_hp(char_id, tree)
			var max_mp: int = party.get_max_mp(char_id, tree)
			if save_ver < 8:
				var base_hp: int = (party.roster[char_id] as CharacterData).max_hp
				var base_mp: int = (party.roster[char_id] as CharacterData).max_mp
				# Old saves capped at base stat — treat as full health
				if loaded_hp > 0 and loaded_hp == base_hp and max_hp > base_hp:
					loaded_hp = max_hp
				if loaded_mp == base_mp and max_mp > base_mp:
					loaded_mp = max_mp
			party.character_vitals[char_id]["current_hp"] = clampi(loaded_hp, 0, max_hp)
			party.character_vitals[char_id]["current_mp"] = clampi(loaded_mp, 0, max_mp)

	for char_id: String in party.roster:
		if not party.character_vitals.has(char_id):
			party.initialize_vitals(char_id, tree)
			DebugLogger.log_info("Initialized vitals for character without saved data: %s" % char_id, "SaveManager")

	return party


# === Validation ===

func _validate(data: Dictionary) -> bool:
	if not data.has("version"):
		DebugLogger.log_error("Save file missing version field", "SaveManager")
		return false
	var version: int = int(data.version)
	if version < 1 or version > SAVE_VERSION:
		DebugLogger.log_error("Save version unsupported: expected 1-%d, got %d" % [
			SAVE_VERSION, version
		], "SaveManager")
		return false
	return true
