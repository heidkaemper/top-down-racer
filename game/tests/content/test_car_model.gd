extends TestCase


func test_car_bounds() -> void:
	var g := CarModel.build_grid(Color("#e8322c"), Color.WHITE)
	assert_true(g.count() > 200, "car should have a few hundred voxels")
	for p: Vector3i in g.cells:
		var c := g.center_of(p)
		assert_true(absf(c.x) <= 0.68 and c.y >= 0.0 and c.y <= 1.15 and absf(c.z) <= 1.25, "voxel out of bounds at %s" % c)
		if failures.size() > 0:
			return


func test_headlights_at_front() -> void:
	var g := CarModel.build_grid(Color("#2f7bff"), Color.WHITE)
	var found := false
	for p: Vector3i in g.cells:
		if g.cells[p] == Color("#fff6b0"):
			found = true
			assert_true(g.center_of(p).z < -1.0, "headlight must be at the front (-Z)")
	assert_true(found, "car needs headlights")
