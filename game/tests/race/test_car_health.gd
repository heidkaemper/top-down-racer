extends TestCase


func test_damage_and_wreck() -> void:
	var h := CarHealth.new()
	assert_true(not h.damage(60.0), "60 does not wreck")
	assert_true(h.damage(40.0), "100 wrecks")
	assert_true(h.is_wrecked(), "is wrecked")
	assert_true(not h.damage(10.0), "no damage while wrecked")


func test_shield_holds_for_a_fixed_time() -> void:
	var h := CarHealth.new()
	h.shield = true
	h.damage(30.0)
	h.damage(30.0, true)
	assert_almost(h.hp, 100.0, 0.001, "every hit is absorbed while the shield is up")
	for i in int(CarHealth.SHIELD_TIME * 10) + 1:
		h.tick(0.1)
	assert_true(not h.shield, "shield gone after its time")
	h.damage(30.0)
	assert_almost(h.hp, 70.0, 0.001, "hits land again")


func test_respawn_after_delay() -> void:
	var h := CarHealth.new()
	h.damage(100.0)
	var due := false
	for i in 21:
		due = h.tick(0.1) or due
	assert_true(due, "respawn after 2 s")
	assert_almost(h.hp, 100.0, 0.001, "full hp")
	assert_true(not h.damage(20.0) and h.hp == 100.0, "invulnerable right after respawn")


func test_repair() -> void:
	var h := CarHealth.new()
	h.damage(70.0)
	h.repair()
	assert_almost(h.hp, 100.0, 0.001, "repaired")
