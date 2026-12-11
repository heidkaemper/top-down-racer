extends TestCase

const TRACKS := ["racetrack", "forest", "desert"]


func _def(name: String) -> TrackDef:
	return load("res://tracks/%s_def.tres" % name)


func test_every_track_has_one_shortcut() -> void:
	for name in TRACKS:
		assert_eq(_def(name).shortcuts.size(), 1, "%s: one shortcut" % name)


func test_gravel_in_the_lane() -> void:
	for name in TRACKS:
		var def := _def(name)
		var curve := TrackCurve.from_def(def)
		var lane := ShortcutLane.new(def.shortcuts[0], curve)
		var sm := SurfaceMap.new(def, curve)
		assert_eq(sm.surface_at(lane.a.lerp(lane.b, 0.5)), SurfaceMap.Surface.GRAVEL, "%s: gravel in the middle of the lane" % name)
		assert_eq(sm.surface_at(lane.a), SurfaceMap.Surface.ASPHALT, "%s: the road stays road" % name)


func test_gravel_is_slow_without_turbo() -> void:
	var t: CarTuning = load("res://cars/default_tuning.tres")
	assert_true(t.surface_speed[SurfaceMap.Surface.GRAVEL] < t.surface_speed[SurfaceMap.Surface.SAND], "slower than sand")


func test_barriers_open_for_the_lane() -> void:
	for name in TRACKS:
		var def := _def(name)
		var curve := TrackCurve.from_def(def)
		var lane := ShortcutLane.new(def.shortcuts[0], curve)
		for line in BarrierBuilder.barrier_points(def, curve):
			for p in line:
				assert_true(lane.distance(p) > lane.half_width, "%s: barrier in the lane at %s" % [name, p])


func test_barriers_line_the_lane() -> void:
	for name in TRACKS:
		var def := _def(name)
		var curve := TrackCurve.from_def(def)
		var lane := ShortcutLane.new(def.shortcuts[0], curve)
		var dir := (lane.b - lane.a).normalized()
		var side := dir.cross(Vector3.UP)
		var lines := BarrierBuilder.barrier_points(def, curve)
		var checked := 0
		for k in range(1, 40):
			var mid := lane.a.lerp(lane.b, k / 40.0)
			for sgn in [-1.0, 1.0]:
				var edge: Vector3 = mid + side * sgn * (lane.half_width + BarrierBuilder.LANE_MARGIN)
				var near: Dictionary = curve.nearest(edge)
				if near["distance"] < def.barrier_offset_at(near["s"]) + 0.5:
					continue  # track or run-off: free to drive
				checked += 1
				var best := INF
				for line in lines:
					for p in line:
						best = minf(best, Vector2(p.x - edge.x, p.z - edge.z).length())
				assert_true(best < 1.0, "%s: no barrier beside the lane at %s (nearest %.1f)" % [name, edge, best])
		assert_true(checked > 5, "%s: lane leaves the track: %d samples" % [name, checked])


func test_a_lap_over_the_shortcut_counts() -> void:
	for name in TRACKS:
		var def := _def(name)
		var rt := TrackBuilder.build(def, false)
		add_to_tree(rt)
		var c := rt.curve()
		var lt := LapTracker.new(c, rt.checkpoint_s, rt.shortcut_spans())
		var sc: TrackShortcut = def.shortcuts[0]
		var lane := ShortcutLane.new(sc, c)
		var path: Array[Vector3] = []
		var s := rt.start_s - 5.0
		var to_from := c.wrap_s(sc.s_from - (rt.start_s - 5.0))
		while s < rt.start_s - 5.0 + to_from:
			path.append(c.point_at(c.wrap_s(s)))
			s += 0.33  # 20 units/s at 60 fps
		var steps := int(lane.a.distance_to(lane.b) / 0.33)
		for k in steps:
			path.append(lane.a.lerp(lane.b, float(k) / steps))
		s = sc.s_to
		var rest := c.wrap_s(rt.start_s + 5.0 - sc.s_to)
		while s < sc.s_to + rest:
			path.append(c.point_at(c.wrap_s(s)))
			s += 0.33
		var t := 0.0
		var wrong := false
		for p in path:
			lt.update(p, t)
			wrong = wrong or lt.wrong_way
			t += 1.0 / 60.0
		assert_eq(lt.laps_completed, 1, "%s: the lap counts" % name)
		assert_true(not wrong, "%s: no wrong-way warning in the lane" % name)
		rt.queue_free()


func test_a_jump_elsewhere_still_does_not_count() -> void:
	var def := _def("racetrack")
	var rt := TrackBuilder.build(def, false)
	add_to_tree(rt)
	var c := rt.curve()
	var lt := LapTracker.new(c, rt.checkpoint_s, rt.shortcut_spans())
	var t := 0.0
	var s := rt.start_s - 5.0
	while s < rt.start_s + 100.0:
		lt.update(c.point_at(c.wrap_s(s)), t)
		s += 1.0
		t += 0.05
	s += 80.0  # jump across the infield, not along the shortcut
	while s < rt.start_s + c.length + 5.0:
		lt.update(c.point_at(c.wrap_s(s)), t)
		s += 1.0
		t += 0.05
	assert_eq(lt.laps_completed, 0, "cutting elsewhere does not count")
