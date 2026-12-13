extends TestCase

var track: TrackRuntime
var cars: Array[CarController] = []
var obs: Obstacles
var hits: Array = []
var warned := 0


func _setup(name: String, car_s: Array[float], sight: Array[float] = []) -> void:
	track = load("res://tracks/%s.tscn" % name).instantiate()
	add_to_tree(track)
	var c := track.curve()
	for s in car_s:
		var car: CarController = load("res://cars/car.tscn").instantiate()
		add_to_tree(car)
		car.setup(Color.RED)
		car.input = InputFrame.new()
		car.global_position = c.point_at(s)
		car.look_at(car.global_position + c.tangent_at(s), Vector3.UP)
		cars.append(car)
	if sight.is_empty():
		for k in cars.size():
			sight.append(1.0)
	var tuning: CarTuning = load("res://cars/default_tuning.tres")
	var line := RacingLine.build(c, track.def, tuning.max_speed, tuning.corner_grip * 0.85)
	obs = Obstacles.new()
	add_to_tree(obs)
	obs.setup(track.def.world, c, track.def, line, track.start_s, cars,
		func(i: int) -> bool: return not cars[i].is_wrecked(), sight, 7)
	obs.hit.connect(func(t: int, kind: int) -> void: hits.append([t, kind, cars[t].spin_time_left()]))
	obs.warned.connect(func(_p: Vector3) -> void: warned += 1)


## until back in WAIT or frame limit
func _cross(bc: BoarCrossing) -> void:
	for other in obs.crossings():
		other.wait_left = 999.0
	bc.wait_left = 0.0
	obs.active = true
	await wait_physics_frames(2)
	var n := 0
	while bc.phase != BoarCrossing.Phase.WAIT and n < 1200:
		await wait_physics_frames(1)
		n += 1


func test_boar_spins_a_car_once() -> void:
	var probe: TrackRuntime = load("res://tracks/forest.tscn").instantiate()
	add_to_tree(probe)
	var tuning: CarTuning = load("res://cars/default_tuning.tres")
	var line := RacingLine.build(probe.curve(), probe.def, tuning.max_speed, tuning.corner_grip * 0.85)
	var s: float = ObstacleSpots.crossings(probe.def, probe.curve(), line, probe.start_s)[0]
	_setup("forest", [s] as Array[float])
	await _cross(obs.crossings()[0])
	assert_eq(hits.size(), 1, "one hit per car and crossing: %s" % [hits])
	if hits.size() > 0:
		assert_eq(hits[0][1], Obstacles.Kind.BOAR, "a boar hit")
		assert_true(hits[0][2] > 0.5, "the car spins")


func test_wreck_is_not_hit() -> void:
	var probe: TrackRuntime = load("res://tracks/forest.tscn").instantiate()
	add_to_tree(probe)
	var tuning: CarTuning = load("res://cars/default_tuning.tres")
	var line := RacingLine.build(probe.curve(), probe.def, tuning.max_speed, tuning.corner_grip * 0.85)
	var s: float = ObstacleSpots.crossings(probe.def, probe.curve(), line, probe.start_s)[0]
	_setup("forest", [s] as Array[float])
	cars[0].set_wrecked(true)
	await _cross(obs.crossings()[0])
	assert_eq(hits.size(), 0, "wrecks are not hit")


func test_herd_crosses_and_waits() -> void:
	_setup("forest", [0.0] as Array[float])
	var bc: BoarCrossing = obs.crossings()[0]
	await _cross(bc)
	assert_eq(bc.phase, BoarCrossing.Phase.WAIT, "back to waiting")
	assert_true(bc.wait_left >= BoarCrossing.WAIT_MIN and bc.wait_left <= BoarCrossing.WAIT_MAX, "wait %f" % bc.wait_left)
	var far := track.def.barrier_offset_at(bc.s)
	for i in bc.herd_size():
		var lat := bc.pig_lateral(i)
		assert_true(absf(lat) > far and signf(lat) == -bc.side, "pig %d beyond the far barrier: %f (side %f)" % [i, lat, bc.side])
	assert_eq(warned, 1, "warned once")


func test_nothing_while_inactive() -> void:
	_setup("forest", [0.0] as Array[float])
	await wait_physics_frames(1200)
	for bc in obs.crossings():
		assert_eq(bc.phase, BoarCrossing.Phase.WAIT, "still waiting")
	assert_eq(warned, 0, "no warning")


func test_bots_see_by_chance() -> void:
	_setup("forest", [0.0, 2.0] as Array[float], [0.0, 1.0] as Array[float])
	var bc: BoarCrossing = obs.crossings()[0]
	bc.wait_left = 0.0
	obs.active = true
	var n := 0
	while bc.phase != BoarCrossing.Phase.CROSS and n < 200:
		await wait_physics_frames(1)
		n += 1
	await wait_physics_frames(120)
	assert_eq(obs.hazards_for(0).size(), 0, "car 0 never sees boars")
	assert_true(obs.hazards_for(1).size() >= 3, "car 1 sees the herd: %d" % obs.hazards_for(1).size())


func test_tumbleweed_slows_and_bursts() -> void:
	_setup("desert", [300.0] as Array[float])
	obs.active = true
	var tw: Tumbleweeds = obs.tumbleweeds()
	tw.set_physics_process(false)  # no own spawns
	var car := cars[0]
	car.linear_velocity = track.curve().tangent_at(300.0) * 12.0
	await wait_physics_frames(2)
	var before := car.forward_speed()
	tw.set_physics_process(true)
	tw.spawn_timer = 999.0
	tw.spawn(302.5, 0.0)
	var n := 0
	while hits.is_empty() and n < 60:
		await wait_physics_frames(1)
		n += 1
	await wait_physics_frames(2)
	assert_eq(hits.size(), 1, "hit once")
	assert_almost(car.forward_speed(), before * Tumbleweeds.SLOW, 0.8, "slowed: %f -> %f" % [before, car.forward_speed()])
	assert_eq(tw.count(), 0, "burst and gone")


func test_tumbleweeds_spawn_ahead_capped() -> void:
	_setup("desert", [260.0, 420.0, 620.0] as Array[float])
	var spawns: Array[float] = []
	obs.tumbleweeds().spawned.connect(func(s: float) -> void: spawns.append(s))
	obs.active = true
	var most := 0
	for k in 60:
		await wait_physics_frames(30)
		most = maxi(most, obs.tumbleweeds().count())
	assert_true(spawns.size() >= 5, "spawns: %d" % spawns.size())
	assert_true(most <= Tumbleweeds.MAX, "at most %d at once: %d" % [Tumbleweeds.MAX, most])
	var c := track.curve()
	for s in spawns:
		var ok := false
		for cs in [260.0, 420.0, 620.0]:
			var d := fposmod(s - cs, c.length)
			if d >= Tumbleweeds.AHEAD_MIN - 0.01 and d <= Tumbleweeds.AHEAD_MAX + 0.01:
				ok = true
		assert_true(ok, "spawn %f ahead of a car" % s)


## car 0 sideways into the first corner's apex cone
func _kick_cone() -> Array:
	_setup("racetrack", [0.0] as Array[float])
	obs.active = true
	var cone: TrafficCone = obs.cones()[2]
	var home: Vector3 = cone.home.origin
	var c := track.curve()
	var n := c.nearest(home)
	var right := c.right_at(n["s"])
	var dir := right * signf((home - c.point_at(n["s"])).dot(right))
	var car := cars[0]
	car.global_position = Vector3(home.x, 0, home.z) - dir * 6.0
	car.look_at(car.global_position + dir, Vector3.UP)
	await wait_physics_frames(1)
	car.linear_velocity = dir * 15.0
	var before := 0.0
	var last := 0.0
	var left := -1
	for k in 60:
		await wait_physics_frames(1)
		if before == 0.0 and cone.global_position.distance_to(home) > 0.05:
			before = last  # speed the frame before the touch
			left = 15
		last = car.forward_speed()
		if left > 0:
			left -= 1
			if left == 0:
				break
	return [cone, home, before, car.forward_speed()]


func test_cone_flies_car_barely_slows() -> void:
	var r := await _kick_cone()
	var cone: TrafficCone = r[0]
	assert_true(cone.global_position.distance_to(r[1]) > 1.0, "cone moved: %f" % cone.global_position.distance_to(r[1]))
	assert_true(r[2] > 10.0, "car was fast before the knock: %f" % r[2])
	var drag := cars[0].tuning.rolling_drag * 0.25  # coasting for 15 frames
	assert_true(r[3] > 0.9 * r[2] - drag, "car kept its speed: %f -> %f" % [r[2], r[3]])
	assert_true(cone.knocked_over(), "lies over")


func test_cone_returns_home() -> void:
	var r := await _kick_cone()
	var cone: TrafficCone = r[0]
	cars[0].global_position = Vector3(5000, 0, 5000)
	await wait_physics_frames(int((TrafficCone.RESET_TIME + 2.0 * TrafficCone.SHRINK + 1.5) * 60.0))
	assert_true(cone.global_position.distance_to(r[1]) < 0.1, "back home: %f" % cone.global_position.distance_to(r[1]))
	assert_true(not cone.knocked_over(), "upright again")


func test_lava_rock_harmless_while_falling() -> void:
	_setup("volcano", [300.0] as Array[float])
	obs.active = true
	var rocks: LavaRocks = obs.lava_rocks()
	rocks.spawn_timer = 999.0
	rocks.spawn(300.0, 0.0)
	assert_eq(obs.hazards_for(0).size(), 1, "bot sees the warning")
	await wait_physics_frames(int(LavaRocks.WARN_TIME * 60.0) - 10)
	assert_eq(hits.size(), 0, "no hit before landing")
	await wait_physics_frames(20)
	assert_eq(hits.size(), 1, "hit once after landing")
	assert_eq(hits[0][1], Obstacles.Kind.LAVA_ROCK)


func test_lava_rock_slows_and_crumbles() -> void:
	_setup("volcano", [300.0] as Array[float])
	obs.active = true
	var rocks: LavaRocks = obs.lava_rocks()
	rocks.set_physics_process(false)
	var car := cars[0]
	car.linear_velocity = track.curve().tangent_at(300.0) * 12.0
	await wait_physics_frames(2)
	var before := car.forward_speed()
	rocks.set_physics_process(true)
	rocks.spawn_timer = 999.0
	rocks.spawn(302.5, 0.0, 0.0)
	var n := 0
	while hits.is_empty() and n < 60:
		await wait_physics_frames(1)
		n += 1
	await wait_physics_frames(2)
	assert_eq(hits.size(), 1, "hit once")
	assert_almost(car.forward_speed(), before * 0.5, 0.8, "half the speed: %f -> %f" % [before, car.forward_speed()])
	await wait_physics_frames(int(LavaRocks.CRUMBLE_TIME * 60.0) + 5)
	assert_eq(rocks.count(), 0, "crumbled and gone")


func test_lava_rocks_spawn_ahead_capped_and_free() -> void:
	var at: Array[float] = [200.0, 420.0, 600.0]
	_setup("volcano", at)
	var spawns: Array[float] = []
	obs.lava_rocks().spawned.connect(func(s: float) -> void: spawns.append(s))
	obs.active = true
	var most := 0
	for k in 60:
		await wait_physics_frames(30)
		most = maxi(most, obs.lava_rocks().count())
	assert_true(spawns.size() >= 5, "spawns: %d" % spawns.size())
	assert_true(most <= LavaRocks.MAX, "at most %d at once: %d" % [LavaRocks.MAX, most])
	var c := track.curve()
	for s in spawns:
		assert_true(ObstacleSpots.is_free(track.def, c, s, track.start_s), "spawn %f in a free zone" % s)
		var ok := false
		for cs in at:
			var d := fposmod(s - cs, c.length)
			if d >= LavaRocks.AHEAD_MIN - 0.01 and d <= LavaRocks.AHEAD_MAX + 0.01:
				ok = true
		assert_true(ok, "spawn %f ahead of a car" % s)


func test_lava_rock_warning_stays_above_a_slope() -> void:
	_setup("volcano", [150.0] as Array[float])
	obs.height_query = track.height_at_pos
	var rocks: LavaRocks = obs.lava_rocks()
	rocks.spawn_timer = 999.0
	var s := 225.0  # dune flank
	rocks.spawn(s, 0.0)
	await wait_physics_frames(int(LavaRocks.WARN_TIME * 60.0))
	var shadow: Node3D = obs.hazards_for(0)[0]
	var c := track.curve()
	for k in 8:
		var a := k * TAU / 8.0
		var rim := shadow.global_position + Vector3(cos(a), 0, sin(a)) * LavaRocks.RADIUS
		assert_true(shadow.global_position.y >= track.height_at_pos(rim) + 0.02, "rim %d buried" % k)
	assert_true(absf(track.def.slope_at(s)) > 0.1, "test spot is steep: %f" % track.def.slope_at(s))
