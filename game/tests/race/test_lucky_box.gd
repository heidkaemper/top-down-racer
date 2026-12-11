extends TestCase

const BOX_ITEMS := [PickupField.Item.OIL, PickupField.Item.SHIELD, PickupField.Item.GLOVE,
	PickupField.Item.TURBO, PickupField.Item.ROCKET, PickupField.Item.SPLAT,
	PickupField.Item.SMOKE, PickupField.Item.TRIPLE]


func _shares(place: int, count := 12) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var counts := {}
	for k in 4000:
		var it: int = LuckyBox.roll(place, count, rng)
		counts[it] = counts.get(it, 0) + 1
	var out := {}
	for it in counts:
		out[it] = counts[it] / 4000.0
	return out


func test_only_box_items() -> void:
	for place in [1, 2, 6, 12]:
		for it in _shares(place):
			assert_true(it in BOX_ITEMS, "unexpected item %d for place %d" % [it, place])


func test_the_leader_gets_defence() -> void:
	var s := _shares(1)
	for it in [PickupField.Item.ROCKET, PickupField.Item.SPLAT, PickupField.Item.TRIPLE]:
		assert_eq(s.get(it, 0.0), 0.0, "no attack item %d for the leader" % it)
	assert_true(s.get(PickupField.Item.OIL, 0.0) + s.get(PickupField.Item.SHIELD, 0.0) > 0.55, "mostly oil and shield: %s" % s)


func test_the_last_gets_attack() -> void:
	var last := _shares(12)
	var mid := _shares(6)
	var attack := 0.0
	for it in [PickupField.Item.TURBO, PickupField.Item.ROCKET, PickupField.Item.SPLAT, PickupField.Item.TRIPLE]:
		attack += last.get(it, 0.0)
	assert_true(attack > 0.8, "mostly attack and catch-up: %s" % last)
	assert_true(last.get(PickupField.Item.TRIPLE, 0.0) > 0.08, "triple rockets at the back")
	assert_true(mid.get(PickupField.Item.ROCKET, 0.0) > 0.0, "the middle gets some rockets too")


func test_smoke_for_the_front() -> void:
	assert_true(_shares(1).get(PickupField.Item.SMOKE, 0.0) > 0.1, "leader")
	assert_eq(_shares(12).get(PickupField.Item.SMOKE, 0.0), 0.0, "not for the last")


func test_the_chasers_get_rockets() -> void:
	for count in [8, 12]:
		for place in [2, 3]:
			var s := _shares(place, count)
			assert_true(s.get(PickupField.Item.ROCKET, 0.0) > 0.28, "rockets for place %d of %d: %s" % [place, count, s])


func test_more_turbos_at_the_back() -> void:
	var back: float = _shares(12).get(PickupField.Item.TURBO, 0.0)
	assert_true(back > 0.38, "turbo for the last: %f" % back)
	var mid: float = _shares(6).get(PickupField.Item.TURBO, 0.0)
	assert_true(back > mid + 0.1, "more than in the middle")


func test_less_oil_overall() -> void:
	var oil := 0.0
	for place in range(1, 13):
		oil += _shares(place).get(PickupField.Item.OIL, 0.0)
	assert_true(oil / 12.0 < 0.13, "oil share over the field: %f" % (oil / 12.0))


func test_models_for_box_and_bucket() -> void:
	for it in [PickupField.Item.BOX, PickupField.Item.AMMO, PickupField.Item.SPLAT,
			PickupField.Item.SMOKE, PickupField.Item.TRIPLE]:
		var m := ItemModels.build(it)
		var mi: MeshInstance3D = m.get_child(0)
		assert_true(mi.mesh.get_surface_count() > 0, "model for item %d" % it)
		m.free()


func test_the_ammo_symbol_is_plain() -> void:
	var colors := {}
	for ix in 13:
		for iy in 10:
			for iz in 13:
				var c: Variant = ItemModels._ammo_voxel(Vector3(-0.6 + ix * 0.1, iy * 0.1, -0.6 + iz * 0.1))
				if c != null:
					colors[c] = true
	assert_true(colors.size() <= 3, "at most three colours: %d" % colors.size())


func test_roulette_spins_and_lands_on_the_item() -> void:
	var shown := {}
	var early := 0
	var late := 0
	var last := -1
	var t := 0.0
	while t < LuckyBox.ROLL_TIME:
		var it: int = LuckyBox.roulette_item(t, PickupField.Item.ROCKET)
		assert_true(it in LuckyBox.ITEMS, "only box items: %d" % it)
		shown[it] = true
		if it != last and last >= 0:
			if t < 0.4:
				early += 1
			elif t > LuckyBox.ROLL_TIME - 0.4:
				late += 1
		last = it
		t += 1.0 / 60.0
	assert_true(shown.size() >= 5, "shows many items: %d" % shown.size())
	assert_true(early > late, "slows down (%d changes early, %d late)" % [early, late])
	assert_eq(LuckyBox.roulette_item(LuckyBox.ROLL_TIME, PickupField.Item.ROCKET), PickupField.Item.ROCKET, "lands on the item")
