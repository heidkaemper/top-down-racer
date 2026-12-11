extends TestCase


func test_hit_flash_fades() -> void:
	var car: CarController = load("res://cars/car.tscn").instantiate()
	add_to_tree(car)
	car.setup(Color.RED)
	var fx := CarFx.new()
	add_to_tree(fx)
	fx.setup(car, Color.RED)
	var model: GeometryInstance3D = car.get_node("Model")
	fx.hit_flash()
	assert_true(model.material_overlay != null, "flash visible right after a hit")
	fx.update(CarHealth.new(), 0.3)
	assert_true(model.material_overlay == null, "flash gone after a moment")


func test_wreck_cubes_land_on_the_dune() -> void:
	var car: CarController = load("res://cars/car.tscn").instantiate()
	add_to_tree(car)
	car.setup(Color.RED)
	car.ground_query = func(_p: Vector3, _d: Vector3) -> Vector2: return Vector2(1.5, 0.0)
	await wait_physics_frames(2)
	var fx := CarFx.new()
	add_to_tree(fx)
	fx.setup(car, Color.RED)
	fx.shatter()
	for i in 60:
		fx._animate_cubes(1.0 / 60.0)
	assert_true(fx.lowest_cube_y() >= 1.5, "cubes rest on the dune, lowest at %f" % fx.lowest_cube_y())


func test_fx_tilts_with_the_car_on_a_slope() -> void:
	var car: CarController = load("res://cars/car.tscn").instantiate()
	add_to_tree(car)
	car.setup(Color.RED)
	car.ground_query = func(_p: Vector3, _d: Vector3) -> Vector2: return Vector2(0.8, 0.15)
	await wait_physics_frames(2)
	var fx := CarFx.new()
	add_to_tree(fx)
	fx.setup(car, Color.RED)
	fx.update(CarHealth.new(), 0.016)
	var up := fx.global_transform.basis.y.normalized()
	assert_true(absf(up.dot(-car.global_transform.basis.z)) > 0.1, "shield ring follows the slope")

