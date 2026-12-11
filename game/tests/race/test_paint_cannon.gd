extends TestCase


func _fire(c: PaintCannon, seconds: float) -> int:
	var shots := 0
	for k in int(seconds * 60.0):
		shots += c.tick(1.0 / 60.0, true)
	return shots


func _wait(c: PaintCannon, seconds: float) -> void:
	for k in int(seconds * 60.0):
		c.tick(1.0 / 60.0, false)


func test_starts_half_full() -> void:
	var c := PaintCannon.new()
	c.reset()
	assert_eq(c.ammo(), 10)
	assert_almost(c.ready_fraction(), 1.0 / 3.0)
	assert_eq(_fire(c, 5.0), 10, "ten balls, then it is empty")


func test_does_not_reload_by_itself() -> void:
	var c := PaintCannon.new()
	c.reset()
	_fire(c, 5.0)
	_wait(c, 10.0)
	assert_eq(c.ammo(), 0, "no reloading over time")


func test_bucket_refills_up_to_the_magazine() -> void:
	var c := PaintCannon.new()
	c.reset()
	assert_eq(PaintCannon.MAGAZINE, 30)
	assert_true(not c.is_full())
	assert_true(c.add_ammo(15), "takes a bucket")
	assert_eq(c.ammo(), 25)
	assert_true(c.add_ammo(15), "takes another one")
	assert_eq(c.ammo(), 30, "never more than the magazine")
	assert_true(c.is_full())
	assert_true(not c.add_ammo(5), "full: leaves the bucket")


func test_bucket_size_by_place() -> void:
	assert_eq(PaintCannon.pack_for(1, 12), 5, "the leader gets a few")
	assert_eq(PaintCannon.pack_for(12, 12), 15, "the last gets a lot")
	var mid: int = PaintCannon.pack_for(6, 12)
	assert_true(mid > 5 and mid < 15, "the middle in between: %d" % mid)
	assert_eq(PaintCannon.pack_for(1, 1), 10, "alone on the track: the middle amount")


func test_a_wreck_keeps_the_ammo() -> void:
	var c := PaintCannon.new()
	c.reset()
	c.tick(1.0 / 60.0, true)
	c.cancel_burst()
	assert_eq(c.ammo(), 9, "only the burst ends")


func test_shots_reach_further() -> void:
	assert_almost(Projectiles.PAINT_RANGE, 35.0)


func test_hits_are_a_bit_stronger_now_that_ammo_is_scarce() -> void:
	assert_almost(PaintCannon.DAMAGE, 2.5)
