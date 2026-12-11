extends TestCase

const FWD := Vector3(0, 0, -1)


func test_right_behind_is_in_the_wake() -> void:
	assert_true(Slipstream.in_wake(Vector3.ZERO, FWD, 18.0, Vector3(0, 0, -6), FWD, 18.0))


func test_too_far_beside_or_ahead_is_not() -> void:
	assert_true(not Slipstream.in_wake(Vector3.ZERO, FWD, 18.0, Vector3(0, 0, -15), FWD, 18.0), "too far")
	assert_true(not Slipstream.in_wake(Vector3.ZERO, FWD, 18.0, Vector3(2.5, 0, -6), FWD, 18.0), "beside")
	assert_true(not Slipstream.in_wake(Vector3.ZERO, FWD, 18.0, Vector3(0, 0, 6), FWD, 18.0), "behind me")
	assert_true(not Slipstream.in_wake(Vector3.ZERO, FWD, 18.0, Vector3(0, 0, -6), -FWD, 18.0), "oncoming")
	assert_true(not Slipstream.in_wake(Vector3.ZERO, FWD, 5.0, Vector3(0, 0, -6), FWD, 5.0), "too slow")


func test_builds_up_and_fades_in_half_a_second() -> void:
	var d := 0.0
	for k in 15:
		d = Slipstream.step(d, true, 1.0 / 60.0)
	assert_true(d > 0.4 and d < 0.6, "half built after 0.25 s: %f" % d)
	for k in 30:
		d = Slipstream.step(d, true, 1.0 / 60.0)
	assert_almost(d, 1.0)
	for k in 30:
		d = Slipstream.step(d, false, 1.0 / 60.0)
	assert_almost(d, 0.0)
