extends TestCase


func _run(rs: RaceState, seconds: float, progress: Array[float], laps: Array[int]) -> void:
	var t := 0.0
	while t < seconds:
		rs.tick(0.1, progress, laps)
		t += 0.1


func test_placing_by_progress() -> void:
	var rs := RaceState.new(3, [0] as Array[int])
	_run(rs, 4.0, [10.0, 50.0, 30.0] as Array[float], [0, 0, 0] as Array[int])
	assert_eq(rs.placing(), [1, 2, 0] as Array[int], "order by progress")
	assert_eq(rs.position_of(0), 3, "human is third")


func test_ends_when_all_humans_finish() -> void:
	var rs := RaceState.new(2, [0] as Array[int])
	_run(rs, 4.0, [0.0, 0.0] as Array[float], [0, 0] as Array[int])
	_run(rs, 0.2, [3100.0, 100.0] as Array[float], [5, 0] as Array[int])
	assert_eq(rs.phase, RaceState.Phase.DONE, "race over when the only human finished")
	assert_eq(rs.placing()[0], 0, "human first")


func test_grace_ends_race_with_stuck_bot() -> void:
	var rs := RaceState.new(3, [0, 1] as Array[int])
	_run(rs, 4.0, [0.0, 0.0, 0.0] as Array[float], [0, 0, 0] as Array[int])
	_run(rs, 0.2, [3100.0, 500.0, 900.0] as Array[float], [5, 0, 1] as Array[int])
	assert_eq(rs.phase, RaceState.Phase.FINISHING, "grace period running")
	_run(rs, 30.1, [3100.0, 500.0, 900.0] as Array[float], [5, 0, 1] as Array[int])
	assert_eq(rs.phase, RaceState.Phase.DONE, "grace over")
	assert_eq(rs.placing(), [0, 2, 1] as Array[int], "unfinished placed by progress")
