extends TestCase


func _hold(c: PaintCannon, seconds: float, holding: bool) -> int:
	var shots := 0
	for i in int(seconds * 60.0):
		shots += c.tick(1.0 / 60.0, holding)
	return shots


func test_tap_fires_few_balls() -> void:
	var c := PaintCannon.new()
	var shots := _hold(c, 0.25, true)
	assert_true(shots >= 2 and shots <= 3, "a short tap fires 2-3 balls, got %d" % shots)


func test_paint_hits_car_ahead() -> void:
	var a: CarController = load("res://cars/car.tscn").instantiate()
	var b: CarController = load("res://cars/car.tscn").instantiate()
	add_to_tree(a)
	add_to_tree(b)
	a.setup(Color.RED)
	b.setup(Color.BLUE)
	b.global_position = Vector3(0, 0, -10)
	var p := Projectiles.new()
	add_to_tree(p)
	p.setup([a, b] as Array[CarController], func(_i: int) -> bool: return true, null, Callable())
	var hits: Array[int] = []
	p.hit.connect(func(target: int, _kind: int, _from: int) -> void: hits.append(target))
	p.fire(Projectiles.Kind.PAINT, 0, Vector3(0, 0.6, -1.5), Vector3(0, 0, -1), Color.RED)
	await wait_physics_frames(40)
	assert_eq(hits, [1] as Array[int], "hits the car ahead, never the shooter")


func test_rocket_homes_in() -> void:
	var a: CarController = load("res://cars/car.tscn").instantiate()
	var b: CarController = load("res://cars/car.tscn").instantiate()
	add_to_tree(a)
	add_to_tree(b)
	a.setup(Color.RED)
	b.setup(Color.BLUE)
	b.global_position = Vector3(7, 0, -20)
	var p := Projectiles.new()
	add_to_tree(p)
	p.setup([a, b] as Array[CarController], func(_i: int) -> bool: return true, null, Callable())
	var hits: Array[int] = []
	p.hit.connect(func(target: int, _kind: int, _from: int) -> void: hits.append(target))
	p.fire(Projectiles.Kind.ROCKET, 0, Vector3(0, 0.6, -1.8), Vector3(0, 0, -1), Color.WHITE, 1)
	await wait_physics_frames(90)
	assert_eq(hits, [1] as Array[int], "rocket steers into the target beside the line")


func test_rocket_never_turns_back() -> void:
	var a: CarController = load("res://cars/car.tscn").instantiate()
	var b: CarController = load("res://cars/car.tscn").instantiate()
	add_to_tree(a)
	add_to_tree(b)
	a.setup(Color.RED)
	b.setup(Color.BLUE)
	b.global_position = Vector3(2.0, 0, -1.0)  # beside: the rocket flies past
	var p := Projectiles.new()
	add_to_tree(p)
	p.setup([a, b] as Array[CarController], func(_i: int) -> bool: return true, null, Callable())
	p.fire(Projectiles.Kind.ROCKET, 0, Vector3(0, 0.6, -1.8), Vector3(0, 0, -1), Color.WHITE, 1)
	var worst := 0.0
	for i in 60:
		await wait_physics_frames(1)
		if p.shot_count() == 0:
			break
		worst = maxf(worst, rad_to_deg(Vector3(0, 0, -1).angle_to(p._shots[0]["vel"])))
	assert_true(worst < 90.0, "no loop back to a target behind: turned %.0f deg" % worst)
