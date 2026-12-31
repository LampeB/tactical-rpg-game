extends GutTest
## move_and_slide() can hold the leader still in the corner of a wall and a piece of
## furniture, whatever way the player pushes (dungeon_player.gd, _slip_out_of_corner).

const RoomScene = preload("res://scenes/dungeon_world/room_instance.tscn")
const _Player = preload("res://scenes/dungeon_world/dungeon_player.gd")
## Seeds of the walks: 198 was held for good before the leader could slip out (found among 500).
const WALKS: Array = [198, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9]
const TICKS := 2400
## A leader that turns every 25 ticks and has not moved for this long is held.
const HELD_TICKS := 400


func after_each() -> void:
	Input.action_release("move_up")


## Leaders walk at random, "forward" held, among the furniture of one room. The ticks are
## played at once instead of waiting for twenty seconds.
func test_no_corner_holds_the_leader() -> void:
	GameManager.new_game()
	GameManager.party.squad.clear()  # no model: only the bodies matter
	var data := RoomData.new()
	data.id = "room_9"
	data.room_type = Enums.RoomType.EVENT
	var room: Node3D = RoomScene.instantiate()
	add_child_autofree(room)
	room.setup(data, [])
	var rng := RandomNumberGenerator.new()
	var leaders: Array[CharacterBody3D] = []
	for i in range(WALKS.size()):
		var leader: CharacterBody3D = _Player.new()
		leader.collision_layer = 0
		leader.position = Vector3(0.0, 0.1, 3.0)
		add_child_autofree(leader)
		leader.set_physics_process(false)
		leaders.append(leader)
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_press("move_up")
	var held: Array[String] = []
	var outside: int = 0
	var walked: float = 0.0
	for n in range(leaders.size()):
		var leader: CharacterBody3D = leaders[n]
		rng.seed = WALKS[n]
		var last: Vector3 = leader.position
		var still: int = 0
		for tick in range(TICKS):
			if tick % 25 == 0:
				leader.rotation.y = rng.randf() * TAU
			var from: Vector3 = leader.position
			leader._physics_process(1.0 / 60.0)
			walked += leader.position.distance_to(from)
			still = still + 1 if leader.position.distance_to(last) < 0.02 else 0
			if still == 0:
				last = leader.position
			if still == HELD_TICKS:
				held.append("walk %d at %s" % [WALKS[n], leader.position])
		if maxf(absf(leader.position.x), absf(leader.position.z)) > 7.5:
			outside += 1
	assert_gt(walked / WALKS.size(), 30.0, "metres walked by a leader: the test does walk")
	assert_eq(held, [] as Array[String], "held in a corner")
	assert_eq(outside, 0, "nobody went through a wall")


func _wall(size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	body.position = at
	add_child_autofree(body)


## Pushes a leader against walls for a second, then tells how far it strays in the next one.
func _strays(yaw: float) -> float:
	var leader: CharacterBody3D = _Player.new()
	leader.collision_layer = 0
	leader.position = Vector3(0.0, 0.1, 0.0)
	leader.rotation.y = yaw
	add_child_autofree(leader)
	leader.set_physics_process(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_press("move_up")
	for tick in range(60):
		leader._physics_process(1.0 / 60.0)
	var held_at: Vector3 = leader.position
	var most: float = 0.0
	for tick in range(60):
		leader._physics_process(1.0 / 60.0)
		most = maxf(most, leader.position.distance_to(held_at))
	Input.action_release("move_up")
	return most


func test_pushing_into_a_flat_wall_leaves_the_leader_still() -> void:
	GameManager.new_game()
	GameManager.party.squad.clear()
	_wall(Vector3(40.0, 0.2, 40.0), Vector3(0.0, -0.1, 0.0))
	_wall(Vector3(40.0, 4.0, 0.7), Vector3(0.0, 2.0, -1.0))
	for degrees in [0.0, 1.0, -3.0, 5.0, -5.0, 8.0, 10.0, -10.0, 14.0, -14.0]:
		assert_lt(await _strays(deg_to_rad(degrees)), 0.01, "%d degrees from head-on" % degrees)


func test_pushing_into_a_plain_corner_leaves_the_leader_still() -> void:
	GameManager.new_game()
	GameManager.party.squad.clear()
	_wall(Vector3(40.0, 0.2, 40.0), Vector3(0.0, -0.1, 0.0))
	_wall(Vector3(40.0, 4.0, 0.7), Vector3(0.0, 2.0, -1.0))
	_wall(Vector3(0.7, 4.0, 40.0), Vector3(-1.0, 2.0, 0.0))
	for degrees in [20.0, 30.0, 45.0, 60.0, 70.0]:
		assert_lt(await _strays(deg_to_rad(degrees)), 0.01, "%d degrees into the corner" % degrees)
