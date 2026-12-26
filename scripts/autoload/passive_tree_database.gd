extends Node
## Autoload: loads the unified passive skill tree from JSON at startup.
## Access: PassiveTreeDatabase.get_passive_tree()

const _PassiveTreeData = preload("res://scripts/resources/passive_tree_data.gd")
const _PassiveNodeData = preload("res://scripts/resources/passive_node_data.gd")
const _StatModifier = preload("res://scripts/resources/stat_modifier.gd")

const JSON_PATH := "res://data/passive_trees/tree_unified.json"

var _tree = null

const _STAT_MAP: Dictionary = {
	"MAX_HP": 0, "MAX_MP": 1, "SPEED": 2, "LUCK": 3,
	"PHYSICAL_ATTACK": 4, "PHYSICAL_DEFENSE": 5,
	"MAGICAL_ATTACK": 6, "MAGICAL_DEFENSE": 7,
	"CRITICAL_RATE": 8, "CRITICAL_DAMAGE": 9,
	"PHYSICAL_SCALING": 10, "MAGICAL_SCALING": 11,
}

const _MODIFIER_TYPE_MAP: Dictionary = {
	"FLAT": 0,
	"PERCENT": 1,
}

const _TIER_MAP: Dictionary = {
	"MINOR": 0,
	"NOTABLE": 1,
	"KEYSTONE": 2,
}

const _PREREQ_MODE_MAP: Dictionary = {
	"ALL": 0,
	"ANY": 1,
}


func _ready() -> void:
	_tree = _load_from_json(JSON_PATH)
	if _tree:
		DebugLogger.log_info("Loaded passive tree from JSON (%d nodes)" % _tree.nodes.size(), "PassiveTreeDB")
	else:
		DebugLogger.log_warn("Failed to load passive tree: %s" % JSON_PATH, "PassiveTreeDB")


## Returns the single unified passive tree shared by all characters.
func get_passive_tree():
	return _tree


func _load_from_json(path: String):
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		DebugLogger.log_warn("Cannot open JSON: %s" % path, "PassiveTreeDB")
		return null

	var json := JSON.new()
	var err: int = json.parse(file.get_as_text())
	file.close()

	if err != OK:
		DebugLogger.log_warn("JSON parse error in %s: %s" % [path, json.get_error_message()], "PassiveTreeDB")
		return null

	var data: Dictionary = json.get_data()
	var tree = _PassiveTreeData.new()
	tree.display_name = data.get("display_name", "Skill Tree")
	tree.starting_nodes.assign(data.get("starting_nodes", []))

	var nodes_data: Array = data.get("nodes", [])
	var nodes_built: Array = []
	for i in range(nodes_data.size()):
		var nd: Dictionary = nodes_data[i]
		var node = _build_node(nd)
		if node:
			nodes_built.append(node)

	tree.nodes.assign(nodes_built)
	tree.build_caches()
	return tree


func _build_node(nd: Dictionary):
	if not nd.has("id") or nd["id"] == "":
		return null

	var node = _PassiveNodeData.new()
	node.id = nd.get("id", "")
	node.display_name = nd.get("display_name", "")
	node.description = nd.get("description", "")
	node.tier = _TIER_MAP.get(nd.get("tier", "MINOR"), 0)
	node.gold_cost = nd.get("gold_cost", 50)
	node.special_effect_id = nd.get("special_effect_id", "")
	node.prerequisite_mode = _PREREQ_MODE_MAP.get(nd.get("prerequisite_mode", "ALL"), 0)

	var prereqs_raw: Array = nd.get("prerequisites", [])
	var prereqs: Array = []
	for i in range(prereqs_raw.size()):
		prereqs.append(str(prereqs_raw[i]))
	node.prerequisites.assign(prereqs)

	var mods_raw: Array = nd.get("stat_modifiers", [])
	var mods: Array = []
	for i in range(mods_raw.size()):
		var md: Dictionary = mods_raw[i]
		var mod = _StatModifier.new()
		mod.stat = _STAT_MAP.get(md.get("stat", "MAX_HP"), 0)
		mod.modifier_type = _MODIFIER_TYPE_MAP.get(md.get("modifier_type", "FLAT"), 0)
		mod.value = float(md.get("value", 0.0))
		mods.append(mod)
	node.stat_modifiers.assign(mods)

	var pos_raw: Array = nd.get("position", [0.0, 0.0])
	node.position = Vector2(float(pos_raw[0]), float(pos_raw[1]))

	return node
