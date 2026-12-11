extends TestCase


func test_camera_position_75() -> void:
	var p := FollowCamera.compute_position(Vector3.ZERO, 75.0, 75.0)
	assert_almost(p.x, 0.0, 0.01, "x")
	assert_almost(p.y, 72.444, 0.01, "y")
	assert_almost(p.z, 19.411, 0.01, "z")


func test_rects_four_players_4k() -> void:
	var r := SplitLayout.view_rects(4, Vector2(3840, 2160))
	assert_eq(r.size(), 4, "four views")
	for rect: Rect2 in r:
		assert_almost(rect.size.x, 1918.0, 0.01, "width")
		assert_almost(rect.size.y, 1078.0, 0.01, "height")
	assert_almost(r[1].position.x - r[0].end.x, 4.0, 0.01, "vertical gap")
	assert_almost(r[2].position.y - r[0].end.y, 4.0, 0.01, "horizontal gap")


func _chase_car(pos := Vector3.ZERO) -> Array:
	var car: CarController = load("res://cars/car.tscn").instantiate()
	add_to_tree(car)
	car.setup(Color.RED)
	car.input = InputFrame.new()
	car.global_position = pos
	var cam := ChaseCamera.new()
	cam.target = car
	add_to_tree(cam)
	cam.snap()
	return [car, cam]


func test_chase_camera_sits_behind_and_above() -> void:
	var r := _chase_car()
	var cam: ChaseCamera = r[1]
	# car looks along -Z
	assert_almost(cam.global_position.x, 0.0, 0.01, "centred behind")
	assert_almost(cam.global_position.z, ChaseCamera.DISTANCE, 0.01, "behind the car")
	assert_true(cam.global_position.y > 2.5 and cam.global_position.y < 5.0, "low, above the car: %f" % cam.global_position.y)
	assert_true((-cam.global_transform.basis.z).z < -0.8, "looks forward along the track")
	assert_true(cam.near <= 0.15, "near plane close enough: nothing near the camera is cut off")


func test_chase_camera_ignores_a_spin() -> void:
	var r := _chase_car()
	var car: CarController = r[0]
	var cam: ChaseCamera = r[1]
	car.linear_velocity = Vector3(0, 0, -15)
	car.spin(1.0)
	await wait_physics_frames(20)
	assert_true(cam.global_position.z - car.global_position.z > ChaseCamera.DISTANCE * 0.8, "still behind along the driving direction: %s vs %s" % [cam.global_position, car.global_position])


func test_chase_camera_stays_above_the_ground() -> void:
	var r := _chase_car()
	var cam: ChaseCamera = r[1]
	cam.height_query = func(p: Vector3) -> float: return 6.0 if p.z > 3.0 else 0.0  # high dune behind
	cam.snap()
	assert_true(cam.global_position.y >= 6.0 + ChaseCamera.MIN_ABOVE_GROUND - 0.01, "above the dune: %f" % cam.global_position.y)


func test_chase_camera_holds_still_on_oil() -> void:
	var r := _chase_car()
	var car: CarController = r[0]
	var cam: ChaseCamera = r[1]
	car.linear_velocity = Vector3(0, 0, -15)
	await wait_physics_frames(5)
	var before := cam.yaw()
	car.slip(1.2)  # like an oil puddle
	car.spin(0.6)
	await wait_physics_frames(30)
	assert_almost(angle_difference(before, cam.yaw()), 0.0, 0.01, "the view does not turn while the car spins")
	await wait_physics_frames(150)
	var v := car.linear_velocity
	if v.length() > ChaseCamera.VELOCITY_FOLLOW:
		var want := atan2(-v.x, -v.z)
		assert_true(absf(angle_difference(want, cam.yaw())) < 0.3, "afterwards it settles behind the car again")
