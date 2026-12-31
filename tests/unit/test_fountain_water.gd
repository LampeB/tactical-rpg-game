extends GutTest
## FountainWater: the moving water stays in the basins of `fountain.glb`.

const FOUNTAIN := "res://assets/voxelgen/village/fountain.glb"


func test_it_replaces_the_still_water() -> void:
	var fountain: Node3D = autofree((load(FOUNTAIN) as PackedScene).instantiate())
	FountainWater.fill(fountain)
	assert_false((fountain.find_child("water", true, false) as Node3D).visible)
	assert_true(fountain.has_node("FountainWater"))


func test_the_pool_fills_the_octagon() -> void:
	var columns: PackedVector2Array = FountainWater._pool_columns()
	var octagon: float = 8.0 * tan(PI / 8.0) * pow(FountainWater.POOL_RADIUS, 2.0)
	assert_almost_eq(columns.size() * pow(FountainWater.COLUMN, 2.0), octagon, octagon * 0.03)
	var furthest: float = 0.0
	for at in columns:
		for i in range(8):
			furthest = maxf(furthest, at.dot(Vector2.from_angle(TAU * i / 8.0)))
	assert_lt(furthest, FountainWater.POOL_RADIUS + 0.001)


func test_only_the_water_mirrors_the_square() -> void:
	var water: FountainWater = autofree(FountainWater.new())
	var probe: ReflectionProbe = water.find_children("*", "ReflectionProbe", true, false)[0]
	assert_eq(probe.reflection_mask, FountainWater.WATER_LAYER)
	assert_eq(probe.cull_mask & FountainWater.WATER_LAYER, 0, "it is not in its own picture")
