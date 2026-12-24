extends Node3D
## What the party left in each room of the dungeon (docs/loot-and-economy.md, "In a
## dungeon"). While it exists the stash is closed: the ground of the party's room is
## where items go and come from (Party.get_store()). A sack stands where they lie.

const _RoomInstance = preload("res://scenes/dungeon_world/room_instance.gd")

const SACK_PIECE := "loot_sack"
const REACH      := 1.8
const _FLOOR_TOP := 0.05
## Steps from the party to the sack, and room it leaves around the prop in the middle.
const _SACK_STEP  := 1.5
const _PROP_ROOM  := 2.6

var _items: Dictionary = {}  ## room id -> Array of ItemData
var _sacks: Dictionary = {}  ## room id -> MeshInstance3D
var _room_id: String = ""
var _party: Party = null


## The scene is out of the tree while another screen is up: only its end opens the stash.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		close()


## The party is now in this room: its ground takes the place of the stash.
func enter(room_id: String, party: Party) -> void:
	_room_id = room_id
	_party = party
	if _party:
		_party.close_stash(_items.get_or_add(room_id, []))


## The party leaves the dungeon: the stash opens again, what was left is lost.
func close() -> void:
	if _party and _items.has(_room_id) and is_same(_party.get_store(), _items[_room_id]):
		_party.open_stash()
	_party = null


func clear() -> void:
	close()
	for id in _sacks:
		_sacks[id].queue_free()
	_sacks.clear()
	_items.clear()
	_room_id = ""


## Shows or takes away the sack of the party's room. A new one stands beside the party
## (`at`), on the side that is free: away from the prop in the middle, else from the walls.
func refresh(at: Vector3, room_centre: Vector3) -> void:
	if _items.get(_room_id, []).is_empty():
		if _sacks.has(_room_id):
			_sacks[_room_id].queue_free()
			_sacks.erase(_room_id)
		return
	if _sacks.has(_room_id):
		return
	var inward := Vector3(room_centre.x - at.x, 0.0, room_centre.z - at.z)
	var side: float = 1.0 if inward.length() > _PROP_ROOM + _SACK_STEP else -1.0
	var step: Vector3 = Vector3.RIGHT if inward.length() < 0.1 else inward.normalized() * side
	_add_sack(_room_id, at + step * _SACK_STEP)


func _add_sack(room_id: String, at: Vector3) -> void:
	var sack := MeshInstance3D.new()
	sack.mesh = _RoomInstance.kit_mesh(SACK_PIECE)
	sack.position = Vector3(at.x, _FLOOR_TOP, at.z)
	add_child(sack)
	_sacks[room_id] = sack


func is_in_reach(from: Vector3) -> bool:
	var sack: Node3D = _sacks.get(_room_id)
	return sack != null and Vector2(sack.position.x - from.x, sack.position.z - from.z).length() <= REACH


## How many items lie in the whole dungeon.
func count_left() -> int:
	var count: int = 0
	for id in _items:
		count += _items[id].size()
	return count


# ---------------------------------------------------------------------------
# Save (docs/save-system.md, "Dungeon run")
# ---------------------------------------------------------------------------

func snapshot() -> Dictionary:
	var rooms: Dictionary = {}
	for id in _items:
		if _items[id].is_empty() or not _sacks.has(id):
			continue
		var sack: Node3D = _sacks[id]
		rooms[id] = {"items": SaveManager.pack_items(_items[id]), "at": [sack.position.x, sack.position.z]}
	return rooms


func restore(rooms: Dictionary) -> void:
	for id in rooms:
		var items: Array = SaveManager.unpack_items(rooms[id].get("items", []))
		var at: Array = rooms[id].get("at", [])
		if items.is_empty() or at.size() != 2:
			continue
		_items.get_or_add(id, []).assign(items)
		if not _sacks.has(id):
			_add_sack(id, Vector3(float(at[0]), 0.0, float(at[1])))
