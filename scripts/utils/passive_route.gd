class_name PassiveRoute
extends RefCounted
## The way to a passive of the tree and its price (docs/passive-skill-tree.md).
## Each passive costs more than the one before, whichever it is: the shortest
## way is also the cheapest.


## Ids to learn, in order, to know `target`; empty when it is known or cannot be reached.
static func find(tree: PassiveTreeData, known: Array, starts: Array, target: String) -> Array[String]:
	var route: Array[String] = []
	if target in known:
		return route
	var came_from: Dictionary = _explore(tree, known, starts)
	var step: String = target
	while came_from.has(step):
		route.push_front(step)
		step = came_from[step]
	return route


## Gold for the next `count` passives of a hero who knows `known_count` of them.
static func price(known_count: int, count: int) -> int:
	var total: int = 0
	for i in range(count):
		total += Constants.get_passive_cost(known_count + i)
	return total


## Every passive that can be reached -> the one before it ("" for the first ones).
static func _explore(tree: PassiveTreeData, known: Array, starts: Array) -> Dictionary:
	var came_from: Dictionary = {}
	var queue: Array[String] = []
	for id in first_steps(tree, known, starts):
		came_from[id] = ""
		queue.append(id)
	var neighbours: Dictionary = tree.get_neighbor_map()
	while not queue.is_empty():
		var id: String = queue.pop_front()
		for next in neighbours.get(id, []):
			if not came_from.has(next) and not next in known:
				came_from[next] = id
				queue.append(next)
	return came_from


## What can be learnt now: the hero's starting passives and the neighbours of the known ones.
static func first_steps(tree: PassiveTreeData, known: Array, starts: Array) -> Array[String]:
	var steps: Array[String] = []
	var neighbours: Dictionary = tree.get_neighbor_map()
	for id in starts + known.reduce(
			func(near: Array, from: String) -> Array: return near + neighbours.get(from, []), []):
		if not id in known and not id in steps and tree.get_node_by_id(id):
			steps.append(id)
	return steps
