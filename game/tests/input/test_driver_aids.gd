extends TestCase

var car: CarController
var curve: TrackCurve
var def: TrackDef


func _setup(pos := Vector3(0, 0, -200), yaw := 0.0, speed := 0.0) -> void:
	var pts := PackedVector3Array()
	for z in range(0, -400, -10):
		pts.append(Vector3(0, 0, z))
	for x in range(0, 400, 10):
		pts.append(Vector3(x, 0, -400))
	for z in range(-400, 0, 10):
		pts.append(Vector3(400, 0, z))
	for x in range(400, 0, -10):
		pts.append(Vector3(x, 0, 0))
	curve = TrackCurve.from_points(pts)
	def = TrackDef.new()
	car = load("res://cars/car.tscn").instantiate()
	car.tuning = SpeedClass.tuning(load("res://cars/default_tuning.tres"), 1)
	add_to_tree(car)
	car.setup(Color.RED)
	car.input = InputFrame.new()
	car.global_position = pos
	car.rotation.y = yaw
	if speed > 0.0:
		car.linear_velocity = -car.global_transform.basis.z * speed
		await wait_physics_frames(2)


func _aids(assist := false, keyboard := false) -> DriverAids:
	var s := PlayerSettings.new()
	s.assist = assist
	return DriverAids.new(s, keyboard)


## returns the last shaped value
func _steer(a: DriverAids, steer: float, frames := 60) -> float:
	var out := 0.0
	for k in frames:
		var f := InputFrame.new()
		f.steer = steer
		a.apply(f, car, curve, def, 1.0 / 60.0)
		out = f.steer
	return out


func test_half_stick_is_gentle_at_speed_but_not_when_slow() -> void:
	await _setup(Vector3(0, 0, -200), 0.0, car_top())
	var fast := _steer(_aids(), 0.5)
	assert_almost(fast, 0.155, 0.03, "half stick at top speed: gentle")
	car.linear_velocity = Vector3(0, 0, -2)
	await wait_physics_frames(2)
	var slow := _steer(_aids(), 0.5)
	assert_true(slow > 0.25 and slow < 0.32, "half stick when slow: a bit more (%f)" % slow)


func car_top() -> float:
	return SpeedClass.tuning(load("res://cars/default_tuning.tres"), 1).max_speed


func test_full_lock_only_at_the_stick_edge() -> void:
	await _setup(Vector3(0, 0, -200), 0.0, car_top())
	assert_almost(_steer(_aids(), DriverAids.SATURATION), 1.0, 0.001, "full lock at 90 %")
	assert_true(_steer(_aids(), 0.7) < 0.4, "three quarters of the stick is still a normal bend")


func test_reacts_at_once_builds_up_fast_and_releases_at_once() -> void:
	await _setup()
	var a := _aids()
	var first := _steer(a, 1.0, 1)
	assert_true(first > 0.1, "something happens in the first frame: %f" % first)
	assert_true(first < 0.5, "but not full lock at once: %f" % first)
	assert_true(_steer(a, 1.0, 14) > 0.9, "nearly full after a quarter second")
	assert_almost(_steer(a, 0.0, 1), 0.0, 0.001, "let go: straight at once")


func test_a_short_tap_turns_only_a_little() -> void:
	await _setup(Vector3(0, 0, -200), 0.0, car_top())
	var a := _aids()
	var before := car.rotation.y
	for k in 6:  # 0.1 s full lock
		var f := InputFrame.new()
		f.steer = 1.0
		f.throttle = 1.0
		a.apply(f, car, curve, def, 1.0 / 60.0)
		car.input = f
		await wait_physics_frames(1)
	car.input = InputFrame.new()
	await wait_physics_frames(3)
	var turned := rad_to_deg(absf(angle_difference(before, car.rotation.y)))
	assert_true(turned < 7.0, "a 0.1 s tap (11° without the build-up) turns only a few degrees: %.1f°" % turned)
	assert_true(turned > 1.0, "but it does turn: %.1f°" % turned)


func test_keyboard_normal_bend_then_full_lock() -> void:
	await _setup()
	var a := _aids(false, true)
	assert_true(_steer(a, 1.0, 1) < 0.15, "a key press starts gently")
	assert_almost(_steer(a, 1.0, 17), DriverAids.KEY_NORMAL, 0.001, "a normal bend after a quarter second")
	assert_almost(_steer(a, 1.0, 50), 1.0, 0.001, "held on: full lock (turning round)")
	assert_almost(_steer(a, 0.0, 1), 0.0, 0.001, "released: straight")


func test_assist_pulls_back_from_the_edge() -> void:
	await _setup(Vector3(3.4, 0, -200), deg_to_rad(-12.0), 12.0)  # right edge, heading out
	var on := _steer(_aids(true), 0.0, 6)
	var off := _steer(_aids(false), 0.0, 1)
	assert_true(on < -0.05, "assist steers left, back onto the road: %f" % on)
	assert_almost(off, 0.0, 0.001, "no assist: unchanged")


func test_most_of_the_stick_is_for_normal_bends() -> void:
	await _setup(Vector3(0, 0, -200), 0.0, car_top())
	assert_true(_steer(_aids(), 0.8) < 0.5, "80 % of the stick is still a normal bend")
