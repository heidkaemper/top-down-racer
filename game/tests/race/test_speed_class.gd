extends TestCase


func test_tuning_scales_a_copy() -> void:
	var base: CarTuning = load("res://cars/default_tuning.tres")
	var top := base.max_speed
	var slow := SpeedClass.tuning(base, 0)
	assert_almost(slow.max_speed, top * 0.75, 0.001, "gemütlich top speed")
	assert_almost(slow.accel, base.accel * 0.75, 0.001, "accel scaled")
	assert_almost(base.max_speed, top, 0.001, "base unchanged")
	assert_almost(SpeedClass.tuning(base, 2).max_speed, top, 0.001, "schnell = today")


func test_slow_class_car_tops_out_lower() -> void:
	var car: CarController = load("res://cars/car.tscn").instantiate()
	car.tuning = SpeedClass.tuning(load("res://cars/default_tuning.tres"), 0)
	add_to_tree(car)
	car.setup(Color.RED)
	car.input = InputFrame.new()
	car.input.throttle = 1.0
	await wait_physics_frames(300)
	assert_almost(car.forward_speed(), 19.0 * 0.75, 0.5, "top speed %f" % car.forward_speed())
