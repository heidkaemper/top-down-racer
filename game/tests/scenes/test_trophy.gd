extends TestCase


func test_all_tied_winners_are_named() -> void:
	Session.start_cup()
	var infos: Array[Dictionary] = []
	for i in 8:
		infos.append({"name": "Auto %d" % i, "color": Color.WHITE, "is_human": i < 2})
	Session.cup.record([0, 1, 2, 3, 4, 5, 6, 7], infos)
	Session.next_cup_race()
	Session.cup.record([1, 0, 2, 3, 4, 5, 6, 7], infos)
	var scene: Node = load("res://scenes/trophy.tscn").instantiate()
	add_to_tree(scene)
	await wait_physics_frames(2)
	var names: Array = scene.winner_names()
	assert_eq(names.size(), 2, "both tied leaders win")
	assert_true("Auto 0" in names and "Auto 1" in names)
	Session.end_cup()
