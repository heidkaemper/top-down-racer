extends TestCase


func test_ram_damage_values() -> void:
	assert_eq(RamRules.damage(3.0, false), Vector2.ZERO, "light touch")
	var d := RamRules.damage(12.0, false)
	assert_almost(d.x, 7.5, 0.01, "hit car (halfway between 3 and 12)")
	assert_almost(d.y, 3.75, 0.01, "rammer takes half")
	assert_almost(RamRules.damage(30.0, false).x, RamRules.MAX_DAMAGE, 0.01, "capped")
	assert_almost(RamRules.damage(12.0, true).x, 15.0, 0.01, "turbo doubles")


func test_no_ram_damage_against_protected_cars() -> void:
	assert_eq(RamRules.split(15.0, false, false), Vector2.ZERO, "hit car invulnerable or shielded: nobody takes damage")
	assert_true(RamRules.split(15.0, false, true).y > 0.0, "normal ram still hurts the rammer a bit")
