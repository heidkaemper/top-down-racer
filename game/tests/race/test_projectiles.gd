extends TestCase


func test_shots_stop_at_the_narrow_gate() -> void:
	var def: TrackDef = load("res://tracks/forest_def.tres")
	var curve := TrackCurve.from_def(def)
	var pr: Projectiles = add_to_tree(Projectiles.new())
	var cars: Array[CarController] = []
	pr.setup(cars, func(_t: int) -> bool: return true, curve, def.barrier_offset_at)
	var pos := curve.offset_point(104.0, 0.0) + Vector3(0, 0.6, 0)
	pr.fire(Projectiles.Kind.PAINT, 0, pos, curve.right_at(104.0), Color.RED)
	await wait_physics_frames(15)  # 8 units sideways: past the gate logs (3.75), inside the barrier (9.55)
	assert_eq(pr.shot_count(), 0, "paint ball stops at the logs of the gate")


func test_paint_puff_appears_on_the_dune() -> void:
	var def: TrackDef = load("res://tracks/forest_def.tres")
	var curve := TrackCurve.from_def(def)
	var pr: Projectiles = add_to_tree(Projectiles.new())
	var cars: Array[CarController] = []
	pr.setup(cars, func(_t: int) -> bool: return true, curve, def.barrier_offset_at)
	pr.height_query = func(_p: Vector3) -> float: return 2.0
	var pos := curve.offset_point(104.0, 0.0) + Vector3(0, 0.6, 0)
	pr.fire(Projectiles.Kind.PAINT, 0, pos, curve.right_at(104.0), Color.RED)
	await wait_physics_frames(15)
	var puff: Node3D = null
	for c in pr.get_children():
		if c is CPUParticles3D:
			puff = c
	assert_true(puff != null and puff.global_position.y >= 2.0, "puff above the dune")


func test_paint_balls_share_one_material_per_colour() -> void:
	var pr: Projectiles = add_to_tree(Projectiles.new())
	var cars: Array[CarController] = []
	pr.setup(cars, func(_t: int) -> bool: return true, null, Callable())
	pr.fire(Projectiles.Kind.PAINT, 0, Vector3.ZERO, Vector3.FORWARD, Color.RED)
	pr.fire(Projectiles.Kind.PAINT, 0, Vector3.ZERO, Vector3.FORWARD, Color.RED)
	var mats := []
	for c in pr.get_children():
		if c is MeshInstance3D:
			mats.append(c.material_override)
	assert_true(mats.size() == 2 and mats[0] == mats[1], "same colour, same material")


func test_rocket_catches_a_car_driving_just_ahead() -> void:
	var cars: Array[CarController] = []
	for x in 2:
		var c: CarController = add_to_tree(load("res://cars/car.tscn").instantiate())
		c.freeze = true
		cars.append(c)
	var pr: Projectiles = add_to_tree(Projectiles.new())
	pr.setup(cars, func(_t: int) -> bool: return true, null, Callable())
	cars[1].global_position = Vector3(2.0, 0, -5.0)
	var got := []
	pr.hit.connect(func(t: int, _k: int, _f: int) -> void: got.append(t))
	pr.fire(Projectiles.Kind.ROCKET, 0, Vector3(0, 0.6, -1.8), Vector3.FORWARD, Color.WHITE, 1)
	for f in 60:  # top speed, slightly off to the side
		cars[1].global_position += Vector3(0, 0, -19.0 / 60.0)
		await wait_physics_frames(1)
		if not got.is_empty():
			break
	assert_eq(got, [1], "the rocket catches it")


func test_rocket_turns_sharp_enough_for_a_car_close_beside_ahead() -> void:
	var cars: Array[CarController] = []
	for x in 2:
		var c: CarController = add_to_tree(load("res://cars/car.tscn").instantiate())
		c.freeze = true
		cars.append(c)
	var pr: Projectiles = add_to_tree(Projectiles.new())
	pr.setup(cars, func(_t: int) -> bool: return true, null, Callable())
	cars[1].global_position = Vector3(2.2, 0, -4.8)  # 3 m ahead, 2.2 m to the side
	var got := []
	pr.hit.connect(func(t: int, _k: int, _f: int) -> void: got.append(t))
	pr.fire(Projectiles.Kind.ROCKET, 0, Vector3(0, 0.6, -1.8), Vector3.FORWARD, Color.WHITE, 1)
	await wait_physics_frames(30)
	assert_eq(got, [1], "hit, not flown past")
