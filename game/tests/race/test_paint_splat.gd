extends TestCase


func test_splat_covers_a_good_part_but_not_all() -> void:
	var rng := RandomNumberGenerator.new()
	for seed in [1, 2, 3, 4, 5]:
		rng.seed = seed
		for size in [Vector2(1920, 1080), Vector2(960, 540), Vector2(960, 1080)]:
			var s := PaintSplat.make(Color.MAGENTA, size, rng)
			var c := s.coverage()
			assert_true(c > 0.3 and c < 0.5, "covers %.2f of %s" % [c, size])
			s.free()


func test_splat_fades_away() -> void:
	var rng := RandomNumberGenerator.new()
	var s := PaintSplat.make(Color.MAGENTA, Vector2(960, 540), rng)
	add_to_tree(s)
	s.advance(s.hold - 0.1)
	assert_almost(s.modulate.a, 1.0, 0.001, "fully there at first")
	s.advance(0.6)
	assert_true(s.modulate.a < 1.0 and s.modulate.a > 0.0, "fading")
	s.advance(PaintSplat.FADE)
	assert_true(not is_instance_valid(s) or s.is_queued_for_deletion(), "gone")


func test_blobs_slap_onto_the_glass_one_after_another() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var s := PaintSplat.make(Color.MAGENTA, Vector2(960, 540), rng)
	add_to_tree(s)
	assert_true(s.grown() < 0.3, "nothing there at first: %f" % s.grown())
	s.advance(0.12)
	var some: float = s.grown()
	assert_true(some > 0.05 and some < 0.95, "the first blobs land, others not yet: %f" % some)
	s.advance(0.6)
	assert_almost(s.grown(), 1.0, 0.01, "all blobs on the glass")


func test_a_splat_from_further_back_covers_more_and_stays_longer() -> void:
	var rng := RandomNumberGenerator.new()
	var weak_c := 0.0
	var strong_c := 0.0
	for seed in [1, 2, 3, 4, 5]:
		rng.seed = seed
		var weak := PaintSplat.make(Color.MAGENTA, Vector2(960, 540), rng, 0.0)
		rng.seed = seed
		var strong := PaintSplat.make(Color.MAGENTA, Vector2(960, 540), rng, 1.0)
		weak_c += weak.coverage()
		strong_c += strong.coverage()
		assert_true(strong.hold > weak.hold + 2.0, "stays longer: %.1f vs %.1f" % [strong.hold, weak.hold])
		weak.free()
		strong.free()
	assert_true(strong_c > weak_c * 1.5, "covers more: %.2f vs %.2f" % [strong_c / 5.0, weak_c / 5.0])


func test_pixel_blobs_have_no_holes() -> void:
	var rng := RandomNumberGenerator.new()
	for seed in [1, 2, 3, 4, 5, 6, 7, 8]:
		rng.seed = seed
		var s := PaintSplat.make(Color.MAGENTA, Vector2(960, 540), rng, 1.0)
		var px := s.pixel_size()
		for b in s._blobs:
			var cells: Dictionary = s._cells(b, px, 1.0)
			for c: Vector2i in cells:
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var e: Vector2i = c + d
					if cells.has(e):
						continue
					var walled := cells.has(e + Vector2i(1, 0)) and cells.has(e + Vector2i(-1, 0)) \
						and cells.has(e + Vector2i(0, 1)) and cells.has(e + Vector2i(0, -1))
					assert_true(not walled, "a hole at %s (seed %d)" % [e, seed])
		s.free()
