extends TestCase


func _racetrack() -> TrackCurve:
	return TrackCurve.from_def(load("res://tracks/racetrack_def.tres"))


func test_racetrack_length() -> void:
	var c := _racetrack()
	assert_true(c.length >= 550.0 and c.length <= 750.0, "lap length %f should be 550..750" % c.length)


func test_racetrack_separation() -> void:
	var c := _racetrack()
	var sep := c.min_separation(60.0)
	assert_true(sep >= 20.0, "track parts too close: %f" % sep)


func test_lateral_sign() -> void:
	var c := _racetrack()
	for s in [10.0, c.length / 3.0, c.length * 0.7]:
		assert_almost(c.nearest(c.offset_point(s, 2.0)).lateral, 2.0, 0.05, "right of track at s=%f" % s)
		assert_almost(c.nearest(c.offset_point(s, -2.0)).lateral, -2.0, 0.05, "left of track at s=%f" % s)


func test_volcano_is_twisty() -> void:
	var c := TrackCurve.from_def(load("res://tracks/volcano_def.tres"))
	assert_true(c.length >= 600.0 and c.length <= 750.0, "lap length %f" % c.length)
	assert_true(c.min_separation(60.0) >= 20.0, "track parts too close")
	var st := _straights(c)
	assert_true(st.x <= 40.0, "longest straight %f" % st.x)
	assert_true(st.y <= 0.2, "straight share %f" % st.y)


## (longest, share); straight = < 5 deg heading change over 10 units
func _straights(c: TrackCurve) -> Vector2:
	var longest := 0.0
	var run := 0.0
	var total := 0.0
	var s := 0.0
	while s < c.length:
		if rad_to_deg(c.tangent_at(s - 5.0).angle_to(c.tangent_at(s + 5.0))) < 5.0:
			run += 1.0
			total += 1.0
		else:
			longest = maxf(longest, run)
			run = 0.0
		s += 1.0
	return Vector2(maxf(longest, run), total / c.length)
