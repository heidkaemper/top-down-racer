extends TestCase

var cars: Array[CarController] = []
var healths: Array[CarHealth] = []
var fx: ItemEffects
var proj: Projectiles
var hits: Array = []


func _setup(positions: Array[Vector3]) -> void:
	for p in positions:
		var c: CarController = load("res://cars/car.tscn").instantiate()
		add_to_tree(c)
		c.setup(Color.RED)
		c.global_position = p
		cars.append(c)
		healths.append(CarHealth.new())
	proj = Projectiles.new()
	add_to_tree(proj)
	proj.setup(cars, func(_i: int) -> bool: return true, null, Callable())
	fx = ItemEffects.new()
	add_to_tree(fx)
	fx.setup(cars, healths, proj, func(_i: int) -> bool: return true)
	fx.damaged.connect(func(t: int, amount: float, _spin: float, from: int) -> void: hits.append([t, amount, from]))


func test_glove_hits_the_nearest_car_only() -> void:
	_setup([Vector3.ZERO, Vector3(3, 0, 0), Vector3(0, 0, -4.5), Vector3(-2, 0, 2)] as Array[Vector3])
	fx.use(PickupField.Item.GLOVE, 0)
	await wait_physics_frames(2)
	assert_eq(hits.size(), 1, "one car hit")
	assert_eq(hits[0][0], 3, "the nearest one (behind on the left)")
	assert_almost(hits[0][1], ItemEffects.GLOVE_DAMAGE, 0.01, "glove damage")


func test_glove_reaches_the_car_straight_ahead() -> void:
	_setup([Vector3.ZERO, Vector3(0, 0, -5)] as Array[Vector3])
	fx.use(PickupField.Item.GLOVE, 0)
	await wait_physics_frames(2)
	assert_eq(hits.size(), 1, "the car in front is hit")


func test_glove_has_a_limited_reach() -> void:
	_setup([Vector3.ZERO, Vector3(0, 0, -(ItemEffects.GLOVE_RANGE + 1.0)), Vector3(ItemEffects.GLOVE_RANGE + 1.0, 0, 0)] as Array[Vector3])
	fx.use(PickupField.Item.GLOVE, 0)
	await wait_physics_frames(2)
	assert_eq(hits.size(), 0, "nobody in reach")


func test_the_rubber_duck_and_the_lasso_are_gone() -> void:
	assert_true(not PickupField.Item.has("DUCK"), "no duck item any more")
	assert_true(not PickupField.Item.has("LASSO"), "no lasso item any more")


func test_own_oil_ignored_at_first() -> void:
	_setup([Vector3.ZERO] as Array[Vector3])
	fx.use(PickupField.Item.OIL, 0)
	cars[0].global_position = Vector3(0, 0, 2.2)
	await wait_physics_frames(20)
	assert_almost(cars[0].slip_time_left(), 0.0, 0.001, "own oil harmless right after dropping")
	await wait_physics_frames(60)
	assert_true(cars[0].slip_time_left() > 0.0, "but slippery later")


func test_wrench_repairs() -> void:
	_setup([Vector3.ZERO] as Array[Vector3])
	healths[0].damage(60.0)
	fx.use(PickupField.Item.WRENCH, 0)
	assert_almost(healths[0].hp, 100.0, 0.01, "repaired")


func test_glove_throws_the_car_off_its_line() -> void:
	_setup([Vector3.ZERO, Vector3(3, 0, 0)] as Array[Vector3])
	var victim: CarController = cars[1]
	victim.linear_velocity = Vector3(0, 0, -15)
	victim.input.throttle = 1.0
	fx.use(PickupField.Item.GLOVE, 0)
	await wait_physics_frames(40)
	assert_true(victim.global_position.x > 3.0 + 3.0, "pushed well aside: x=%f" % victim.global_position.x)


func test_turbo_item_lasts_longer_than_a_drift_boost() -> void:
	_setup([Vector3.ZERO] as Array[Vector3])
	fx.use(PickupField.Item.TURBO, 0)
	assert_almost(cars[0].boost_time_left(), 3.0, 0.01, "turbo item without places: the middle, 3 s")


func test_turbo_lasts_longer_at_the_back() -> void:
	_setup([Vector3.ZERO] as Array[Vector3])
	fx.place_share = func(_u: int) -> float: return 0.0
	fx.use(PickupField.Item.TURBO, 0)
	assert_almost(cars[0].boost_time_left(), 2.0, 0.01, "leader: 2 s")
	fx.place_share = func(_u: int) -> float: return 1.0
	fx.use(PickupField.Item.TURBO, 0)
	assert_almost(cars[0].boost_time_left(), 4.0, 0.01, "last: 4 s")


func test_oil_dries_up_sooner() -> void:
	assert_almost(ItemEffects.OIL_LIFE, 10.0)


func test_only_a_few_puddles_at_once() -> void:
	_setup([Vector3.ZERO] as Array[Vector3])
	for k in ItemEffects.MAX_OIL + 3:
		cars[0].global_position = Vector3(0, 0, -6.0 * k)
		fx.use(PickupField.Item.OIL, 0)
	assert_eq(fx.hazard_count(), ItemEffects.MAX_OIL, "the oldest dry up")


func test_splat_hits_the_cars_ahead_and_at_least_five() -> void:
	var at: Array[Vector3] = []
	for k in 8:
		at.append(Vector3(4.0 * k, 0, 0))
	_setup(at)
	fx.placing = func() -> Array[int]: return [3, 1, 0, 2, 4, 5, 6, 7] as Array[int]
	var got: Array[int] = []
	fx.splatted.connect(func(t: int, from: int) -> void:
		assert_eq(from, 0, "thrower reported")
		got.append(t))
	var thrown := []
	fx.splat_thrown.connect(func(u: int, n: int) -> void: thrown.append([u, n]))
	fx.use(PickupField.Item.SPLAT, 0)
	assert_true(fx.jet_count() >= 8, "paint jets shoot out in all directions: %d" % fx.jet_count())
	assert_eq(got.size(), 0, "the paint lands after the jets flew out")
	await wait_physics_frames(int(ItemEffects.SPLAT_DELAY * 60.0) + 3)
	got.sort()
	assert_eq(got, [1, 2, 3, 4, 5] as Array[int], "both cars ahead, then the next ones behind up to five")
	assert_eq(thrown, [[0, 5]], "the thrower learns: 5 hit")
	await wait_physics_frames(int(ItemEffects.JET_TIME * 60.0) + 3)
	assert_eq(fx.jet_count(), 0, "jets gone")


func test_splat_from_the_back_hits_everyone_ahead() -> void:
	var at: Array[Vector3] = []
	for k in 8:
		at.append(Vector3(4.0 * k, 0, 0))
	_setup(at)
	fx.placing = func() -> Array[int]: return [1, 2, 3, 4, 5, 6, 7, 0] as Array[int]
	assert_eq(fx.splat_targets(0).size(), 7, "all seven ahead")


func test_a_shield_stops_the_splat() -> void:
	_setup([Vector3.ZERO, Vector3(0, 0, -20)] as Array[Vector3])
	fx.placing = func() -> Array[int]: return [1, 0] as Array[int]
	healths[1].shield = true
	var got := []
	fx.splatted.connect(func(t: int, _f: int) -> void: got.append(t))
	var thrown := []
	fx.splat_thrown.connect(func(u: int, n: int) -> void: thrown.append([u, n]))
	fx.use(PickupField.Item.SPLAT, 0)
	await wait_physics_frames(int(ItemEffects.SPLAT_DELAY * 60.0) + 3)
	assert_eq(got.size(), 0, "no splat behind a shield")
	assert_eq(thrown, [[0, 0]], "the shield hit does not count")
	assert_true(not healths[1].shield, "the shield popped")


func _on_track(ss: Array, lats: Array) -> TrackCurve:
	var curve := TrackCurve.from_def(load("res://tracks/racetrack_def.tres"))
	var ps: Array[Vector3] = []
	for k in ss.size():
		ps.append(curve.offset_point(ss[k], lats[k]))
	_setup(ps)
	for k in ss.size():
		cars[k].global_basis = Basis.looking_at(curve.tangent_at(ss[k]), Vector3.UP)
	fx.curve = curve
	return curve


func test_rocket_targets_only_cars_ahead_it_can_reach() -> void:
	# 1 beside/behind, 2 beside/ahead, 3 well ahead
	_on_track([100.0, 97.0, 103.0, 130.0], [0.0, 2.5, 2.5, 0.0])
	assert_eq(fx.rocket_target(0), 3, "the car well ahead, not the ones beside")


func test_rocket_hits_the_car_just_ahead_a_bit_to_the_side() -> void:
	# a few metres behind, slightly off line
	_on_track([100.0, 106.0], [0.0, 1.6])
	assert_eq(fx.rocket_target(0), 1, "the car just ahead is the target")
	var got := []
	proj.hit.connect(func(t: int, _k: int, _f: int) -> void: got.append(t))
	fx.use(PickupField.Item.ROCKET, 0)
	await wait_physics_frames(40)
	assert_eq(got, [1], "and it is hit")


func test_rocket_has_no_target_when_leading_alone() -> void:
	_on_track([100.0, 97.0, 103.0], [0.0, 2.5, 2.5])
	assert_eq(fx.rocket_target(0), -1, "nobody reachable ahead: fly straight")


func test_smoke_fogs_the_cars_behind() -> void:
	_setup([Vector3.ZERO, Vector3(30, 0, 0)] as Array[Vector3])
	var got := []
	fx.smoked.connect(func(t: int) -> void: got.append(t))
	fx.use(PickupField.Item.SMOKE, 0)
	assert_eq(fx.smoke_count(), 1, "a smoke cloud on the road")
	cars[1].global_position = Vector3(0, 0, ItemEffects.SMOKE_BEHIND)
	await wait_physics_frames(3)
	assert_eq(got, [1], "the car in the smoke, not the thrower")
	await wait_physics_frames(30)
	assert_eq(got, [1], "only once per pass")
	await wait_physics_frames(int(ItemEffects.SMOKE_LIFE * 60.0))
	assert_eq(fx.smoke_count(), 0, "gone after a while")


func test_the_smoke_is_a_wall_across_the_road() -> void:
	_setup([Vector3.ZERO, Vector3(30, 0, 0), Vector3(-30, 0, 0)] as Array[Vector3])
	var got := []
	fx.smoked.connect(func(t: int) -> void: got.append(t))
	fx.use(PickupField.Item.SMOKE, 0)
	cars[1].global_position = Vector3(2.5, 0, ItemEffects.SMOKE_BEHIND)  # beside the wall
	cars[2].global_position = Vector3(0, 0, ItemEffects.SMOKE_BEHIND + 6.0)
	await wait_physics_frames(3)
	assert_eq(got, [1], "wide across, thin along the road")


func test_the_smoke_stays_on_the_road() -> void:
	assert_eq(ItemEffects.smoke_span(0.0, 5.0), Vector2(0.0, ItemEffects.SMOKE_WIDTH), "middle of a wide road")
	var edge := ItemEffects.smoke_span(4.5, 5.0)
	assert_almost(edge.x + edge.y * 0.5, 5.0, 0.01, "moved in from the edge")
	assert_eq(ItemEffects.smoke_span(-2.0, 2.5), Vector2(0.0, 5.0), "never wider than a narrow road")


func test_paint_jets_come_out_of_the_car_low() -> void:
	_setup([Vector3.ZERO, Vector3(0, 0, -8)] as Array[Vector3])
	fx.use(PickupField.Item.SPLAT, 0)
	var start := 0.0
	for j in fx._jets:
		start = maxf(start, (j["node"] as Node3D).global_position.y)
	assert_true(start <= 0.45, "the jets start inside the car body, not on the roof: %f" % start)
	var top := 0.0
	for f in int(ItemEffects.JET_TIME * 60.0):
		await wait_physics_frames(1)
		for j in fx._jets:
			top = maxf(top, (j["node"] as Node3D).global_position.y)
	assert_true(top <= 1.3, "a low arc: %f" % top)
