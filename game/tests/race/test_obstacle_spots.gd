extends TestCase


func _track(name: String) -> TrackRuntime:
	var t: TrackRuntime = load("res://tracks/%s.tscn" % name).instantiate()
	add_to_tree(t)
	return t


func _line(t: TrackRuntime) -> RacingLine:
	var tuning: CarTuning = load("res://cars/default_tuning.tres")
	return RacingLine.build(t.curve(), t.def, tuning.max_speed, tuning.corner_grip * 0.85)


func _median_speed(line: RacingLine, length: float) -> float:
	var v: Array[float] = []
	var s := 0.0
	while s < length:
		v.append(line.speed_at(s))
		s += 2.0
	v.sort()
	return v[v.size() / 2]


func _dist(c: TrackCurve, a: float, b: float) -> float:
	var d := fposmod(a - b, c.length)
	return minf(d, c.length - d)


func test_free_zones() -> void:
	for name in ["racetrack", "forest", "desert", "volcano"]:
		var t := _track(name)
		var c := t.curve()
		assert_true(not ObstacleSpots.is_free(t.def, c, t.start_s, t.start_s), "%s: start line" % name)
		assert_true(not ObstacleSpots.is_free(t.def, c, c.wrap_s(t.start_s + 39.0), t.start_s), "%s: just after the start" % name)
		assert_true(not ObstacleSpots.is_free(t.def, c, c.wrap_s(t.start_s - 39.0), t.start_s), "%s: just before the start" % name)
	var forest := _track("forest")
	assert_true(not ObstacleSpots.is_free(forest.def, forest.curve(), 100.0, forest.start_s), "forest narrow")
	var desert := _track("desert")
	assert_true(not ObstacleSpots.is_free(desert.def, desert.curve(), 150.0, desert.start_s), "desert shortcut start")
	var v := _track("volcano")
	assert_true(not ObstacleSpots.is_free(v.def, v.curve(), v.def.bridges[0].mid(), v.start_s), "volcano bridge")
	var rt := _track("racetrack")
	assert_true(ObstacleSpots.is_free(rt.def, rt.curve(), rt.curve().wrap_s(rt.start_s + 41.0), rt.start_s), "free after 40")


func test_forest_crossings() -> void:
	var t := _track("forest")
	var line := _line(t)
	var c := t.curve()
	var spots := ObstacleSpots.crossings(t.def, c, line, t.start_s)
	assert_eq(spots.size(), 2, "two crossings")
	var med := _median_speed(line, c.length)
	for s in spots:
		assert_true(ObstacleSpots.is_free(t.def, c, s, t.start_s), "free: %f" % s)
		assert_true(line.speed_at(s) >= med, "fast spot %f: %f > %f" % [s, line.speed_at(s), med])
	assert_true(_dist(c, spots[0], spots[1]) >= c.length / 3.0, "far apart")


func test_racetrack_cones() -> void:
	var t := _track("racetrack")
	var line := _line(t)
	var c := t.curve()
	var med := _median_speed(line, c.length)
	var corners := ObstacleSpots.cone_corners(t.def, c, line, t.start_s)
	assert_eq(corners.size(), 2, "two corners")
	for s in corners:
		assert_true(ObstacleSpots.is_free(t.def, c, s, t.start_s), "corner free: %f" % s)
		assert_true(line.speed_at(s) < med, "slow corner %f" % s)
	assert_true(_dist(c, corners[0], corners[1]) >= 80.0, "corners apart")
	var wz := ObstacleSpots.work_zone(t.def, c, line, t.start_s, corners)
	assert_true(ObstacleSpots.is_free(t.def, c, wz, t.start_s), "work zone free")
	assert_true(line.speed_at(wz) >= med, "work zone on a fast part")
	for s in corners:
		assert_true(_dist(c, wz, s) >= 60.0, "work zone away from the corners")
