extends TestCase


func _groups(cells: Array[Vector2i]) -> int:
	var left := {}
	for c in cells:
		left[c] = true
	var groups := 0
	while not left.is_empty():
		groups += 1
		var todo: Array = [left.keys()[0]]
		left.erase(todo[0])
		while not todo.is_empty():
			var c: Vector2i = todo.pop_back()
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if left.has(c + d):
					left.erase(c + d)
					todo.append(c + d)
	return groups


func test_puddle_of_square_cells_with_splashes_inside_the_hit_radius() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var cells := OilPuddle.cells(rng)
	for c in cells:
		var reach := (Vector2(c) + Vector2(0.5, 0.5)).length() * OilPuddle.CELL
		assert_true(reach <= ItemEffects.OIL_RADIUS + 0.6, "stays near the hit area: %f" % reach)
	var area := cells.size() * OilPuddle.CELL * OilPuddle.CELL
	assert_true(area > 2.5 and area < 8.0, "a good puddle: %.1f m²" % area)
	assert_true(_groups(cells) >= 4, "a main puddle plus loose splashes: %d" % _groups(cells))


func test_puddle_is_one_thin_voxel_mesh() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var n := OilPuddle.build(rng)
	assert_eq(n.get_child_count(), 1, "one mesh")
	var mi := n.get_child(0) as MeshInstance3D
	assert_true(mi.mesh is ArrayMesh, "built from cells, not a cylinder")
	var thick := mi.mesh.get_aabb().size.y * mi.scale.y
	assert_true(thick > 0.02 and thick < 0.07, "flat on the road: %f" % thick)
	n.free()


func test_two_puddles_look_different() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var a := OilPuddle.cells(rng)
	var b := OilPuddle.cells(rng)
	assert_true(a != b, "random shape")
