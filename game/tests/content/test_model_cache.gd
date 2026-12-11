extends TestCase


func _mesh(n: Node) -> Mesh:
	if n is MeshInstance3D:
		return n.mesh
	for c in n.get_children():
		var m := _mesh(c)
		if m:
			return m
	return null


func test_models_are_built_once() -> void:
	var builders := {
		"box": func() -> Node3D: return ItemModels.build(PickupField.Item.BOX),
		"rocket": func() -> Node3D: return ItemModels.build(PickupField.Item.ROCKET),
		"tumbleweed": func() -> Node3D: return ObstacleModels.tumbleweed(),
		"cone": func() -> Node3D: return ObstacleModels.cone(),
	}
	for k in builders:
		var a: Node3D = builders[k].call()
		var t0 := Time.get_ticks_usec()
		var b: Node3D = builders[k].call()
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		assert_true(_mesh(a) == _mesh(b), "%s shares its mesh" % k)
		assert_true(ms < 2.0, "%s second build is quick: %.1f ms" % [k, ms])
		a.free()
		b.free()


func test_car_grid_is_built_once() -> void:
	var a := CarModel.build_grid(Color.RED, Color.WHITE)
	assert_true(CarModel.build_grid(Color.RED, Color.WHITE) == a, "same grid for the same colours")
	assert_true(CarModel.build_grid(Color.BLUE, Color.WHITE) != a, "other colours, other grid")
