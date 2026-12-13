extends TestCase


func _infos() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in 12:
		out.append({"name": "Auto %d" % i, "color": Color.WHITE, "is_human": i == 0})
	return out


func test_points_for_the_placings() -> void:
	var cup := Cup.new()
	cup.record([3, 0, 1, 2, 4, 5, 6, 7, 8, 9, 10, 11], _infos())
	assert_eq(cup.total(3), 15, "winner gets 15")
	assert_eq(cup.total(0), 12, "second gets 12")
	assert_eq(cup.total(11), 1, "last of 12 gets 1")
	assert_eq(cup.points_last_race(1), 10)


func test_a_race_is_only_counted_once() -> void:
	var cup := Cup.new()
	cup.record([0, 1, 2, 3, 4, 5, 6, 7], _infos())
	cup.record([0, 1, 2, 3, 4, 5, 6, 7], _infos())
	assert_eq(cup.total(0), 15, "the same race does not count twice")


func test_four_races_in_fixed_order() -> void:
	var cup := Cup.new()
	assert_eq(cup.track_index(), 0)
	assert_true(not cup.is_last_race())
	cup.advance()
	assert_eq(cup.track_index(), 1)
	cup.advance()
	assert_eq(cup.track_index(), 2)
	assert_true(not cup.is_last_race())
	cup.advance()
	assert_eq(cup.track_index(), 3)
	assert_eq(Session.TRACKS[3]["name"], "Vulkan")
	assert_true(cup.is_last_race())


func test_standings_sorted_and_ties_share_the_rank() -> void:
	var cup := Cup.new()
	cup.record([0, 1, 2, 3, 4, 5, 6, 7], _infos())  # 0: 15, 1: 12
	cup.advance()
	cup.record([1, 0, 2, 3, 4, 5, 6, 7], _infos())  # 0: 27, 1: 27
	var st := cup.standings()
	assert_eq(st[0]["index"], 1, "tie: better in the last race listed first")
	assert_eq(st[0]["rank"], 1)
	assert_eq(st[1]["rank"], 1, "same points, same rank")
	assert_eq(st[2]["rank"], 3)
	assert_eq(st[0]["total"], 27)


func test_all_tied_leaders_win() -> void:
	var cup := Cup.new()
	cup.record([0, 1, 2, 3, 4, 5, 6, 7], _infos())
	cup.advance()
	cup.record([1, 0, 2, 3, 4, 5, 6, 7], _infos())
	var w := cup.winners()
	assert_eq(w.size(), 2, "both cars with 27 points win")
	cup.advance()
	cup.record([0, 2, 1, 3, 4, 5, 6, 7], _infos())
	assert_eq(cup.winners().size(), 1, "a clear winner")
	assert_eq(cup.winners()[0]["index"], 0)
