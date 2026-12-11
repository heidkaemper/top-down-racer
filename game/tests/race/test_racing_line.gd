extends TestCase


func _line() -> RacingLine:
	var def: TrackDef = load("res://tracks/racetrack_def.tres")
	return RacingLine.build(TrackCurve.from_def(def), def, 19.0)


func test_line_within_road() -> void:
	var line := _line()
	var s := 0.0
	while s < line.length:
		assert_true(absf(line.lateral_at(s)) <= line.max_lateral + 0.01, "line leaves the road at s=%f" % s)
		if failures.size() > 0:
			return
		s += 1.0


func test_corner_slower_than_straight() -> void:
	var line := _line()
	var lo := INF
	var hi := 0.0
	var s := 0.0
	while s < line.length:
		lo = minf(lo, line.speed_at(s))
		hi = maxf(hi, line.speed_at(s))
		s += 1.0
	assert_true(lo < 0.8 * hi, "corners must be slower (min %f, max %f)" % [lo, hi])
	assert_almost(hi, 19.0, 0.01, "straights at top speed")


func test_forest_line_stays_on_the_narrow_road() -> void:
	var def: TrackDef = load("res://tracks/forest_def.tres")
	var curve := TrackCurve.from_def(def)
	var line := RacingLine.build(curve, def, 19.0)
	for s in range(82, 127, 2):
		assert_true(absf(line.lateral_at(s)) <= def.half_width_at(s) - 1.2 + 0.01, "s=%d lat=%f" % [s, line.lateral_at(s)])
		assert_almost(line.max_lateral_at(s), def.half_width_at(s) - 1.2, 0.01, "max_lateral_at s=%d" % s)


func test_corner_speed_follows_the_grip() -> void:
	var def: TrackDef = load("res://tracks/forest_def.tres")
	var curve := TrackCurve.from_def(def)
	var grippy := RacingLine.build(curve, def, 19.0, 40.0)
	var slippy := RacingLine.build(curve, def, 19.0, 20.0)
	var slower := 0
	for s in range(0, int(curve.length), 4):
		if slippy.speed_at(s) < grippy.speed_at(s) - 0.5:
			slower += 1
	assert_true(slower > 10, "less grip = slower corners (%d samples)" % slower)
