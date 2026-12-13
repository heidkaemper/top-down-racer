extends TestCase


func test_racetrack_has_constant_width() -> void:
	var d: TrackDef = load("res://tracks/racetrack_def.tres")
	for s in range(0, 600, 7):
		assert_almost(d.half_width_at(s), 3.7, 0.001, "s=%d" % s)
		assert_almost(d.barrier_offset_at(s), d.barrier_offset(), 0.001, "s=%d" % s)


func test_forest_narrows_on_the_start_straight() -> void:
	var d: TrackDef = load("res://tracks/forest_def.tres")
	assert_almost(d.half_width_at(40.0), 3.7, 0.001, "before")
	assert_almost(d.half_width_at(104.0), 2.5, 0.001, "core")
	assert_almost(d.barrier_offset_at(104.0), 2.5 + 0.85 + 0.4, 0.01, "barrier moves in")
	assert_true(d.half_width_at(77.0) < 3.7 and d.half_width_at(77.0) > 2.5, "soft road ramp")
	assert_true(d.barrier_offset_at(65.0) < d.barrier_offset(), "barrier funnel starts earlier")
	assert_almost(d.half_width_at(200.0), 3.7, 0.001, "after")


func test_barrier_never_on_the_road() -> void:
	var d: TrackDef = load("res://tracks/forest_def.tres")
	for s in range(40, 170):
		assert_true(d.barrier_offset_at(s) >= d.half_width_at(s) + d.curb_width + 0.3, "s=%d" % s)


func test_racetrack_is_flat() -> void:
	var d: TrackDef = load("res://tracks/racetrack_def.tres")
	for s in range(0, 600, 5):
		assert_almost(d.height_at(s), 0.0, 0.0001, "s=%d" % s)


func test_desert_dunes_rise_and_fall() -> void:
	var d: TrackDef = load("res://tracks/desert_def.tres")
	var dune: Dune = d.dunes[0]
	assert_almost(d.height_at(dune.s_center), dune.height, 0.01, "peak")
	assert_almost(d.height_at(dune.s_center - dune.length), 0.0, 0.0001, "flat before")
	assert_true(d.slope_at(dune.s_center - dune.length * 0.25) > 0.02, "uphill before the crest")
	assert_true(d.slope_at(dune.s_center + dune.length * 0.25) < -0.02, "downhill after the crest")


func test_volcano_bridges_are_raised_and_narrow() -> void:
	var d: TrackDef = load("res://tracks/volcano_def.tres")
	assert_true(d.bridges.size() >= 2 and d.bridges.size() <= 3, "2-3 bridges")
	for b in d.bridges:
		assert_true(d.height_at(b.mid()) >= Bridge.CLEARANCE, "deck high above the lava at %f" % b.mid())
		for s in range(int(b.s_from), int(b.s_to) + 1):
			assert_true(d.half_width_at(s) < d.half_width, "narrow on the bridge at %d" % s)
		assert_true(b.s_to - b.s_from >= b.river_width + 4.0, "deck longer than the river")


func test_volcano_barrier_never_on_the_road() -> void:
	var d: TrackDef = load("res://tracks/volcano_def.tres")
	for s in range(0, 760):
		assert_true(d.barrier_offset_at(s) >= d.half_width_at(s) + d.curb_width + 0.3, "s=%d" % s)


func test_volcano_run_off_is_ash() -> void:
	var d: TrackDef = load("res://tracks/volcano_def.tres")
	var sm := SurfaceMap.new(d, TrackCurve.from_def(d))
	assert_eq(sm.run_off(), SurfaceMap.Surface.ASH)
