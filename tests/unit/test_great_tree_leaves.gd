extends GutTest
## The leaves of the great tree of the square: separate, off the camera's way, always the same.
## They are read from `grow()`: a MultiMesh gives no transform back without a screen.


func test_leaves_are_many_and_leave_holes() -> void:
	var tones := PackedColorArray()
	var places: Array[Transform3D] = GreatTreeLeaves.grow(tones)
	var most: int = GreatTreeLeaves.SPRAYS.size() * GreatTreeLeaves.LEAVES_PER_SPRAY
	assert_between(places.size(), most / 4, most * 9 / 10)
	assert_eq(tones.size(), places.size(), "one colour per leaf")
	var leaves: GreatTreeLeaves = autofree(GreatTreeLeaves.new())
	assert_eq(leaves.multimesh.instance_count, places.size())


func test_leaves_stay_above_the_follow_camera() -> void:
	var lowest: float = INF
	for place: Transform3D in GreatTreeLeaves.grow(PackedColorArray()):
		lowest = minf(lowest, place.origin.y)
	assert_gt(lowest, 4.8, "the camera is stopped at 4.6 m")


func test_leaves_are_the_same_each_time() -> void:
	assert_eq(GreatTreeLeaves.grow(PackedColorArray()), GreatTreeLeaves.grow(PackedColorArray()))
