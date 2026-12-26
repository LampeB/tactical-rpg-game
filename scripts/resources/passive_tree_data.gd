class_name PassiveTreeData
extends Resource
## Defines the unified passive skill tree shared by all characters.

@export var display_name: String = ""
## Ids of the entrances: any hero can learn them first.
@export var starting_nodes: Array[String] = []
@export var nodes: Array[PassiveNodeData] = []

var _node_map: Dictionary = {}
var _neighbor_map: Dictionary = {}


## Populate lookup caches from the nodes array. Called once by PassiveTreeDatabase after loading.
func build_caches() -> void:
	_node_map.clear()
	_neighbor_map.clear()
	for i in range(nodes.size()):
		var node: PassiveNodeData = nodes[i]
		if node:
			_node_map[node.id] = node
	_neighbor_map = _build_neighbor_map()


func get_node_by_id(node_id: String) -> PassiveNodeData:
	if not _node_map.is_empty():
		return _node_map.get(node_id) as PassiveNodeData
	# Fallback linear scan for .tres-loaded trees that haven't called build_caches().
	for i in range(nodes.size()):
		var node: PassiveNodeData = nodes[i]
		if node and node.id == node_id:
			return node
	return null


## Returns a bidirectional adjacency map { node_id: Array[String] of neighbor ids }.
## Result is cached after first call.
func get_neighbor_map() -> Dictionary:
	if _neighbor_map.is_empty() and not nodes.is_empty():
		_neighbor_map = _build_neighbor_map()
	return _neighbor_map


func _build_neighbor_map() -> Dictionary:
	var neighbors: Dictionary = {}
	for i in range(nodes.size()):
		var node: PassiveNodeData = nodes[i]
		if not node:
			continue
		if not neighbors.has(node.id):
			neighbors[node.id] = []
		for j in range(node.prerequisites.size()):
			var prereq_id: String = node.prerequisites[j]
			if not neighbors.has(prereq_id):
				neighbors[prereq_id] = []
			if not neighbors[node.id].has(prereq_id):
				neighbors[node.id].append(prereq_id)
			if not neighbors[prereq_id].has(node.id):
				neighbors[prereq_id].append(node.id)
	return neighbors
