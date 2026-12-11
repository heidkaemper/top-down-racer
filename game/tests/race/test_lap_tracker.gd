extends TestCase

var _rt: TrackRuntime


func _tracker() -> LapTracker:
	_rt = TrackBuilder.build(load("res://tracks/racetrack_def.tres"), false)
	add_to_tree(_rt)
	return LapTracker.new(_rt.curve(), _rt.checkpoint_s)


func test_full_lap_counts() -> void:
	var lt := _tracker()
	var c := _rt.curve()
	var s := _rt.start_s - 5.0
	var t := 0.0
	while s < _rt.start_s + c.length + 5.0:
		lt.update(c.point_at(s), t)
		s += 2.0
		t += 0.1
	assert_eq(lt.laps_completed, 1, "one lap")
	assert_eq(lt.lap_times.size(), 1, "one lap time")


func test_backwards_over_line_no_lap() -> void:
	var lt := _tracker()
	var c := _rt.curve()
	var t := 0.0
	var path: Array[float] = []
	var s := _rt.start_s - 5.0
	while s <= _rt.start_s + 5.0:
		path.append(s)
		s += 1.0
	while s >= _rt.start_s - 10.0:
		path.append(s)
		s -= 1.0
	while s <= _rt.start_s + 10.0:
		path.append(s)
		s += 1.0
	for p in path:
		lt.update(c.point_at(p), t)
		t += 0.1
	assert_eq(lt.laps_completed, 0, "no lap")
	assert_almost(lt.lap_start_time, 0.5, 0.11, "lap time must not restart")


func test_wreck_on_line_no_double_lap() -> void:
	var lt := _tracker()
	var c := _rt.curve()
	var t := 0.0
	var s := _rt.start_s - 5.0
	# one lap, then stop 1 unit before the line
	while s < _rt.start_s + c.length - 1.0:
		lt.update(c.point_at(s), t)
		s += 2.0
		t += 0.1
	var before := lt.laps_completed
	# wreck respawn: 3 units back
	s -= 3.0
	lt.update(c.point_at(s), t)
	while s < _rt.start_s + c.length + 10.0:
		lt.update(c.point_at(s), t)
		s += 1.0
		t += 0.1
	assert_eq(lt.laps_completed, before + 1, "exactly one more lap")
