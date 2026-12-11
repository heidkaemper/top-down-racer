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
