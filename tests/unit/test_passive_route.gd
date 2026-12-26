extends GutTest
## The way to a passive and its price (scripts/utils/passive_route.gd).

## a - b - c - d, with a shortcut a - e - d, and z alone.
const _LINKS := {"a": [], "b": ["a"], "c": ["b"], "d": ["c", "e"], "e": ["a"], "z": []}

var _tree: PassiveTreeData


func before_each() -> void:
	_tree = PassiveTreeData.new()
	for id in _LINKS:
		var node := PassiveNodeData.new()
		node.id = id
		node.prerequisites.assign(_LINKS[id])
		_tree.nodes.append(node)
	_tree.build_caches()


func test_a_first_passive_is_one_step_away() -> void:
	assert_eq(PassiveRoute.find(_tree, [], ["a"], "a"), ["a"] as Array[String])


func test_the_way_is_the_shortest_and_in_order() -> void:
	assert_eq(PassiveRoute.find(_tree, [], ["a"], "d"), ["a", "e", "d"] as Array[String])


func test_links_work_both_ways() -> void:
	assert_eq(PassiveRoute.find(_tree, [], ["d"], "c"), ["d", "c"] as Array[String])


func test_the_way_starts_from_what_is_known() -> void:
	assert_eq(PassiveRoute.find(_tree, ["a", "b"], ["a"], "c"), ["c"] as Array[String])


func test_no_way_to_a_known_or_lost_passive() -> void:
	assert_eq(PassiveRoute.find(_tree, ["a"], ["a"], "a"), [] as Array[String])
	assert_eq(PassiveRoute.find(_tree, ["a"], ["a"], "z"), [] as Array[String])


func test_first_steps_are_the_starts_and_the_neighbours_once() -> void:
	assert_eq(PassiveRoute.first_steps(_tree, ["a"], ["a", "b"]), ["b", "e"] as Array[String])


func test_every_passive_costs_more_than_the_one_before() -> void:
	assert_eq(PassiveRoute.price(0, 0), 0)
	assert_eq(PassiveRoute.price(2, 3), Constants.get_passive_cost(2) \
		+ Constants.get_passive_cost(3) + Constants.get_passive_cost(4))


func test_the_entrances_of_the_game_are_the_passives_without_a_prerequisite() -> void:
	var tree: PassiveTreeData = PassiveTreeDatabase.get_passive_tree()
	var roots: Array[String] = []
	for node in tree.nodes:
		if node.prerequisites.is_empty():
			roots.append(node.id)
	assert_eq(tree.starting_nodes, roots)


func test_every_passive_of_the_game_can_be_reached_from_each_entrance() -> void:
	var tree: PassiveTreeData = PassiveTreeDatabase.get_passive_tree()
	for start in tree.starting_nodes:
		for node in tree.nodes:
			assert_false(PassiveRoute.find(tree, [], [start], node.id).is_empty(),
				"%s can be reached from %s" % [node.id, start])
