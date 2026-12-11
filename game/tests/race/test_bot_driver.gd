extends TestCase

var rt: TrackRuntime
var car: CarController
var bot: BotDriver
var line: RacingLine


func _setup(level: BotDriver.Level) -> void:
	var def: TrackDef = load("res://tracks/racetrack_def.tres")
	rt = TrackBuilder.build(def, false)
	add_to_tree(rt)
	car = load("res://cars/car.tscn").instantiate()
	add_to_tree(car)
	car.setup(Color.RED)
	car.surface_query = rt.surfaces().surface_at
	car.global_transform = rt.start_slots[0]
	line = RacingLine.build(rt.curve(), def, car.tuning.max_speed, car.tuning.corner_grip * 0.85)
	bot = BotDriver.new(line, rt.curve(), level, 1)


func test_bot_drives_half_lap() -> void:
	_setup(BotDriver.Level.SCHWER)
	var curve := rt.curve()
	var last_s: float = curve.nearest(car.global_position)["s"]
	var progress := 0.0
	var on_road := 0
	var frames := 0
	while frames < 2400 and progress < curve.length / 2.0:
		car.input = bot.drive(car, [], 1.0 / 60.0, 0.0)
		await wait_physics_frames(1)
		frames += 1
		var s: float = curve.nearest(car.global_position)["s"]
		var d := s - last_s
		if d < -curve.length / 2.0:
			d += curve.length
		elif d > curve.length / 2.0:
			d -= curve.length
		progress += d
		last_s = s
		var surf := rt.surfaces().surface_at(car.global_position)
		if surf == SurfaceMap.Surface.ASPHALT or surf == SurfaceMap.Surface.CURB:
			on_road += 1
	assert_true(progress >= curve.length / 2.0, "half lap in 40 s, got %f of %f" % [progress, curve.length / 2.0])
	assert_true(on_road >= 0.9 * frames, "on road %d of %d frames" % [on_road, frames])


func test_stuck_bot_requests_reset() -> void:
	_setup(BotDriver.Level.MITTEL)
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(12, 2, 0.8)
	cs.shape = box
	wall.add_child(cs)
	add_to_tree(wall)
	var t: Transform3D = rt.start_slots[0]
	wall.global_transform = Transform3D(t.basis, t.origin - t.basis.z * 2.2 + Vector3(0, 1, 0))
	var asked := false
	for i in 240:
		car.input = bot.drive(car, [], 1.0 / 60.0, 0.0)
		await wait_physics_frames(1)
		if bot.wants_reset():
			asked = true
			break
	assert_true(asked, "stuck bot must ask for a reset within 4 s")


func test_backward_bot_recovers_or_asks_reset() -> void:
	_setup(BotDriver.Level.MITTEL)
	var curve := rt.curve()
	var s := rt.start_s + 200.0
	var t := curve.tangent_at(s)
	car.global_transform = Transform3D(Basis.looking_at(-t, Vector3.UP), curve.point_at(s))
	var start_s: float = curve.nearest(car.global_position)["s"]
	var asked := false
	for i in 600:
		car.input = bot.drive(car, [], 1.0 / 60.0, 0.0)
		await wait_physics_frames(1)
		if bot.wants_reset():
			asked = true
			break
	var gained := curve.wrap_s(curve.nearest(car.global_position)["s"] - start_s)
	assert_true(asked or (gained > 20.0 and gained < curve.length / 2.0), "bot neither recovered nor asked for a reset (progress %f)" % gained)


func test_bot_fires_at_car_ahead() -> void:
	_setup(BotDriver.Level.MITTEL)
	var other: CarController = load("res://cars/car.tscn").instantiate()
	add_to_tree(other)
	other.setup(Color.BLUE)
	var t: Transform3D = car.global_transform
	other.global_transform = Transform3D(t.basis, t.origin - t.basis.z * 10.0)
	bot.drive(car, [car, other], 1.0 / 60.0, 0.0)
	assert_eq(bot.combat(car, [car, other], -1, 100.0, 1.0 / 60.0).x, 0, "needs a moment to aim")
	var fired := false
	for i in 60:
		fired = fired or bot.combat(car, [car, other], -1, 100.0, 1.0 / 60.0).x == 1
	assert_true(fired, "fires at the car ahead after its reaction time")


func test_bot_uses_wrench_when_hurt() -> void:
	_setup(BotDriver.Level.MITTEL)
	bot.drive(car, [car], 1.0 / 60.0, 0.0)
	assert_eq(bot.combat(car, [car], PickupField.Item.WRENCH, 40.0).y, 1, "repairs when hurt")
	assert_eq(bot.combat(car, [car], PickupField.Item.WRENCH, 90.0).y, 0, "keeps it when healthy")


func test_rubber_band() -> void:
	_setup(BotDriver.Level.MITTEL)
	assert_true(bot.speed_factor(80.0) < bot.speed_factor(0.0), "bots far ahead of the players slow down")
	assert_true(bot.speed_factor(-80.0) > bot.speed_factor(0.0), "bots far behind speed up")
	assert_almost(bot.speed_factor(BotDriver.RUBBER_DEAD_ZONE * 0.5), bot.speed_factor(0.0), 0.0001, "no pull when close to the players")


func test_bots_have_their_own_pace() -> void:
	_setup(BotDriver.Level.MITTEL)
	var slow := BotDriver.new(line, rt.curve(), BotDriver.Level.MITTEL, 2, 0.9)
	assert_true(slow.speed_factor(0.0) < bot.speed_factor(0.0), "a slow bot is slower than a fast one")


func test_bots_make_small_mistakes() -> void:
	_setup(BotDriver.Level.LEICHT)
	for i in 3600:
		bot.drive(car, [car], 1.0 / 60.0, 0.0)
	assert_true(bot.mistakes_made >= 5, "an easy bot makes several mistakes per minute, got %d" % bot.mistakes_made)


func test_a_splatted_bot_drives_slower_and_holds_fire() -> void:
	_setup(BotDriver.Level.MITTEL)
	var other: CarController = load("res://cars/car.tscn").instantiate()
	add_to_tree(other)
	other.setup(Color.BLUE)
	var t: Transform3D = car.global_transform
	other.global_transform = Transform3D(t.basis, t.origin - t.basis.z * 10.0)
	var clear := bot.speed_factor(0.0)
	bot.splat(BotDriver.SPLAT_TIME)
	assert_almost(bot.speed_factor(0.0), clear * BotDriver.SPLAT_SPEED, 0.0001, "slower while splatted")
	var fired := false
	for i in 120:
		fired = fired or bot.combat(car, [car, other], -1, 100.0, 1.0 / 60.0).x == 1
	assert_true(not fired, "no shooting with paint on the windscreen")
	for i in int(BotDriver.SPLAT_TIME * 60.0) + 2:
		bot.drive(car, [car], 1.0 / 60.0, 0.0)
	assert_true(not bot.is_splatted(), "clear again later")


func test_bots_use_the_new_power_ups_sensibly() -> void:
	_setup(BotDriver.Level.MITTEL)
	bot.drive(car, [car], 1.0 / 60.0, 0.0)
	assert_eq(bot.combat(car, [car], PickupField.Item.SPLAT, 100.0, 1.0 / 60.0, 1).y, 1, "throws the splat even in front: it hits five")
	assert_eq(bot.combat(car, [car], PickupField.Item.SMOKE, 100.0, 1.0 / 60.0, 1).y, 0, "keeps the smoke with nobody behind")


func test_bots_drive_in_slow_pace_waves() -> void:
	_setup(BotDriver.Level.MITTEL)
	var lo := INF
	var hi := 0.0
	for i in 3600:
		bot.drive(car, [car], 1.0 / 60.0, 0.0)
		var f := bot.speed_factor(0.0)
		lo = minf(lo, f)
		hi = maxf(hi, f)
	assert_true(hi / lo > 1.04 and hi / lo < 1.07, "pace swings a few percent over a minute: %f" % (hi / lo))


func test_a_splatted_bot_weaves_about() -> void:
	_setup(BotDriver.Level.SCHWER)
	var clear := _steer_range()
	bot.splat(BotDriver.SPLAT_TIME)
	var blind := _steer_range()
	assert_true(blind > clear + 0.3, "steers about with paint on the glass (%f vs %f)" % [blind, clear])


func _steer_range() -> float:
	var lo := INF
	var hi := -INF
	for i in 120:
		var f := bot.drive(car, [car], 1.0 / 60.0, 0.0)
		lo = minf(lo, f.steer)
		hi = maxf(hi, f.steer)
	return hi - lo


func test_bot_avoids_hazard() -> void:
	_setup(BotDriver.Level.SCHWER)
	var plain := BotDriver.new(line, rt.curve(), BotDriver.Level.SCHWER, 1)
	var fwd := -car.global_transform.basis.z
	var right := fwd.cross(Vector3.UP)
	car.linear_velocity = fwd * 17.0
	await wait_physics_frames(2)
	var h := Node3D.new()
	add_to_tree(h)
	h.global_position = car.global_position + fwd * 12.0 + right * 0.5
	var a := plain.drive(car, [], 1.0 / 60.0, 0.0)
	var b := bot.drive(car, [], 1.0 / 60.0, 0.0, [h] as Array[Node3D])
	assert_true(b.steer < a.steer - 0.05, "steers away from the hazard on the right: %f vs %f" % [b.steer, a.steer])
	h.add_to_group("boar")
	var plain2 := BotDriver.new(line, rt.curve(), BotDriver.Level.SCHWER, 1)
	var bot2 := BotDriver.new(line, rt.curve(), BotDriver.Level.SCHWER, 1)
	var c := plain2.drive(car, [], 1.0 / 60.0, 0.0)
	var d := bot2.drive(car, [], 1.0 / 60.0, 0.0, [h] as Array[Node3D])
	assert_true(d.throttle < c.throttle or d.brake > c.brake, "slower near a boar: throttle %f/%f brake %f/%f" % [d.throttle, c.throttle, d.brake, c.brake])
