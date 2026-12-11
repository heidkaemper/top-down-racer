extends TestCase


func _car() -> CarController:
	var car: CarController = load("res://cars/car.tscn").instantiate()
	add_to_tree(car)
	car.setup(Color.RED)
	car.input = InputFrame.new()
	return car


func _wall(z_center: float) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20, 2, 0.8)
	cs.shape = box
	wall.add_child(cs)
	add_to_tree(wall)
	wall.global_position = Vector3(0, 1, z_center)
	return wall


func test_reaches_top_speed() -> void:
	var car := _car()
	car.input.throttle = 1.0
	await wait_physics_frames(240)
	assert_true(car.forward_speed() >= 0.9 * car.tuning.max_speed, "speed after 4 s: %f" % car.forward_speed())


func test_steer_right_turns_right() -> void:
	var car := _car()
	car.linear_velocity = Vector3(0, 0, -15)
	car.input.throttle = 1.0
	car.input.steer = 1.0
	await wait_physics_frames(30)
	var fwd := -car.global_transform.basis.z
	assert_true(fwd.x > 0.2, "forward after steering right: %s" % fwd)


func test_drift_boost() -> void:
	var car := _car()
	var levels: Array[int] = []
	car.boosted.connect(func(level: int) -> void: levels.append(level))
	car.linear_velocity = Vector3(0, 0, -18)
	car.input.throttle = 1.0
	car.input.drift = true
	car.input.steer = 1.0
	await wait_physics_frames(90)
	car.input.drift = false
	car.input.steer = 0.0
	var top := 0.0
	for i in 60:
		await wait_physics_frames(1)
		top = maxf(top, car.forward_speed())
	assert_true(levels.has(2), "level 2 boost expected, got %s" % str(levels))
	assert_true(top > car.tuning.max_speed, "boost should push above top speed, max %f" % top)


func test_wall_no_tunnel() -> void:
	var car := _car()
	_wall(-12.0)
	car.input.throttle = 1.0
	car.start_boost(2)
	for i in 120:
		await wait_physics_frames(1)
		if car.global_position.z < -12.0 + 0.4:
			assert_true(false, "car went through the wall (z=%f)" % car.global_position.z)
			return


func test_reverse_off_wall() -> void:
	var car := _car()
	_wall(-1.75)
	car.input.brake = 1.0
	await wait_physics_frames(60)
	assert_true(car.global_position.z >= 2.0, "car should back off the wall, z=%f" % car.global_position.z)


func test_side_push_no_forward_gain() -> void:
	var car := _car()
	car.linear_velocity = Vector3(8, 0, 0)
	await wait_physics_frames(30)
	assert_true(absf(car.forward_speed()) < 1.0, "sideways push must not become forward speed, got %f" % car.forward_speed())


func test_head_on_emits_rammed() -> void:
	var a := _car()
	var b := _car()
	b.global_transform = Transform3D(Basis.looking_at(Vector3(0, 0, 1), Vector3.UP), Vector3(0, 0, -8))
	a.linear_velocity = Vector3(0, 0, -12)
	b.linear_velocity = Vector3(0, 0, 12)
	a.input.throttle = 1.0
	b.input.throttle = 1.0
	var impacts: Array[float] = []
	a.rammed.connect(func(_o: CarController, imp: float) -> void: impacts.append(imp))
	b.rammed.connect(func(_o: CarController, imp: float) -> void: impacts.append(imp))
	await wait_physics_frames(40)
	assert_true(impacts.size() >= 1 and impacts.max() >= 15.0, "head-on impact reported: %s" % str(impacts))


func test_spin_turns_without_steering() -> void:
	var car := _car()
	car.linear_velocity = Vector3(0, 0, -15)
	car.spin(0.5)
	await wait_physics_frames(20)
	var fwd := -car.global_transform.basis.z
	assert_true(absf(fwd.x) > 0.3 or fwd.z > 0.0, "car should be spinning: %s" % fwd)


## after settling into a full-lock turn
func _turn_radius(start_speed: float, throttle: float, drift := false) -> float:
	var car := _car()
	car.linear_velocity = Vector3(0, 0, -start_speed)
	car.input.throttle = throttle
	car.input.steer = 1.0
	car.input.drift = drift
	await wait_physics_frames(30)
	var speed := Vector2(car.linear_velocity.x, car.linear_velocity.z).length()
	var yaw := absf(car.angular_velocity.y)
	car.queue_free()
	return speed / maxf(yaw, 0.001)


func test_full_speed_understeers() -> void:
	var r: float = await _turn_radius(19.0, 1.0)
	assert_true(r >= 10.0, "full speed full lock radius %f should be >= 10" % r)


func test_slower_turns_tighter() -> void:
	var fast: float = await _turn_radius(19.0, 1.0)
	var slow: float = await _turn_radius(10.0, 0.3)
	assert_true(slow < fast * 0.7, "slow radius %f vs fast %f" % [slow, fast])


func test_drift_turns_tighter() -> void:
	var grip_r: float = await _turn_radius(19.0, 1.0)
	var drift_r: float = await _turn_radius(19.0, 1.0, true)
	assert_true(drift_r < grip_r * 0.85, "drift radius %f vs grip %f" % [drift_r, grip_r])


func test_model_rides_on_the_dune() -> void:
	var car := _car()
	car.ground_query = func(_p: Vector3, _d: Vector3) -> Vector2: return Vector2(1.2, 0.1)
	await wait_physics_frames(3)
	assert_almost(car.visual_height(), 1.2, 0.01, "visual height follows the dune")
	assert_true(car.get_node("Model").rotation.x > 0.05, "nose points uphill")


func _top_speed_on_slope(slope: float) -> float:
	var car := _car()
	car.ground_query = func(_p: Vector3, _d: Vector3) -> Vector2: return Vector2(0.0, slope)
	car.input.throttle = 1.0
	await wait_physics_frames(300)
	var v := car.forward_speed()
	car.queue_free()
	return v


func test_uphill_is_a_bit_slower() -> void:
	var up: float = await _top_speed_on_slope(0.15)
	var down: float = await _top_speed_on_slope(-0.15)
	assert_true(up < down - 0.5, "uphill %f vs downhill %f" % [up, down])
	assert_true(down < 19.0 * 1.07, "only a few percent faster downhill: %f" % down)


func test_stun_stops_the_car_for_a_while() -> void:
	var car := _car()
	car.linear_velocity = Vector3(0, 0, -18)
	car.input.throttle = 1.0
	car.stun(1.5)
	await wait_physics_frames(60)
	assert_true(car.forward_speed() < 6.0 and car.linear_velocity.length() < 6.0, "nearly stopped while stunned: %f" % car.linear_velocity.length())
	assert_true(car.is_stunned(), "still out of action after 1 s")
	await wait_physics_frames(60)
	assert_true(not car.is_stunned(), "back in the race after the stun")


func test_one_collision_is_reported_once() -> void:
	var a := _car()
	var b := _car()
	b.global_transform = Transform3D(Basis.looking_at(Vector3(0, 0, 1), Vector3.UP), Vector3(0, 0, -8))
	a.linear_velocity = Vector3(0, 0, -12)
	b.linear_velocity = Vector3(0, 0, 12)
	var reports := [0]
	a.rammed.connect(func(_o: CarController, _i: float) -> void: reports[0] += 1)
	b.rammed.connect(func(_o: CarController, _i: float) -> void: reports[0] += 1)
	await wait_physics_frames(20)
	assert_eq(reports[0], 1, "equal speeds head-on: exactly one report")


func test_drift_charge_resets_when_the_drift_ends() -> void:
	var car := _car()
	car.linear_velocity = Vector3(0, 0, -15)
	car.input.throttle = 1.0
	car.input.drift = true
	car.input.steer = 1.0
	await wait_physics_frames(30)
	car.input.steer = 0.0  # drift ends, Shift still held
	await wait_physics_frames(5)
	assert_almost(car.drift_charge(), 0.0, 0.001, "no charge carried into the next drift")


func _top_speed_on(surface: int, boost: bool) -> float:
	var car := _car()
	car.surface_query = func(_p: Vector3) -> int: return surface
	car.linear_velocity = Vector3(0, 0, -15)
	car.input.throttle = 1.0
	if boost:
		car.start_boost(2, 3.0)
	await wait_physics_frames(150)
	var v := car.forward_speed()
	car.queue_free()
	return v


func test_boost_ignores_the_ground_off_the_road() -> void:
	var grass: float = await _top_speed_on(SurfaceMap.Surface.GRASS, true)
	var asphalt: float = await _top_speed_on(SurfaceMap.Surface.ASPHALT, true)
	assert_almost(grass, asphalt, 0.5, "turbo on grass %f vs asphalt %f" % [grass, asphalt])
	var slow: float = await _top_speed_on(SurfaceMap.Surface.GRASS, false)
	assert_true(slow < asphalt * 0.7, "without turbo grass stays slow: %f" % slow)


func test_boost_with_its_own_duration() -> void:
	var car := _car()
	car.start_boost(2, 2.5)
	assert_almost(car.boost_time_left(), 2.5)
	car.start_boost(1)
	assert_almost(car.boost_time_left(), car.tuning.boost_time_1)


func test_slipstream_raises_the_top_speed_a_little() -> void:
	var car := _car()
	car.draft = 1.0
	car.input.throttle = 1.0
	car.linear_velocity = Vector3(0, 0, -18)
	await wait_physics_frames(240)
	var v := car.forward_speed()
	assert_true(v > car.tuning.max_speed * 1.04 and v < car.tuning.max_speed * 1.08, "slipstream top speed %f" % v)


func test_scale_speed_slows_once() -> void:
	var car := _car()
	car.linear_velocity = Vector3(0, 0, -12)
	await wait_physics_frames(2)
	var before := car.forward_speed()
	car.scale_speed(0.7)
	await wait_physics_frames(2)
	assert_almost(car.forward_speed(), before * 0.7, 0.4, "slowed once: %f -> %f" % [before, car.forward_speed()])
	var after := car.forward_speed()
	await wait_physics_frames(2)
	assert_true(car.forward_speed() > after - 0.4, "only once")


func test_spin_time_left() -> void:
	var car := _car()
	car.spin(0.6)
	assert_almost(car.spin_time_left(), 0.6, 0.001, "spin left")
