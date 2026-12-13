extends TestCase


func _space() -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_SPACE
	ev.pressed = true
	return ev


func test_results_ignore_early_presses() -> void:
	var scene: Node = load("res://scenes/results.tscn").instantiate()
	add_to_tree(scene)
	await wait_physics_frames(1)
	scene._input(_space())
	assert_eq(scene.requested, "", "press right away must be ignored")
	await wait_physics_frames(75)
	scene._input(_space())
	assert_eq(scene.requested, "res://scenes/race.tscn", "press after 1 s restarts")


func _cup_with_race_done() -> void:
	Session.start_cup()
	var infos: Array[Dictionary] = []
	for i in 8:
		infos.append({"name": "Auto %d" % i, "color": Color.WHITE, "is_human": i == 0})
	Session.cup.record([0, 1, 2, 3, 4, 5, 6, 7], infos)


func test_cup_results_go_to_the_next_race() -> void:
	_cup_with_race_done()
	var scene: Node = load("res://scenes/results.tscn").instantiate()
	add_to_tree(scene)
	await wait_physics_frames(75)
	scene._input(_space())
	assert_true(scene.showing_standings, "first the cup standings")
	assert_eq(scene.requested, "", "not on yet")
	scene._input(_space())
	assert_eq(scene.requested, "res://scenes/race.tscn")
	assert_eq(Session.track_path, "res://tracks/forest.tscn", "second cup race is the forest")
	Session.end_cup()


func test_after_the_last_race_comes_the_trophy() -> void:
	_cup_with_race_done()
	for k in Cup.TRACKS.size() - 1:
		Session.next_cup_race()
	var scene: Node = load("res://scenes/results.tscn").instantiate()
	add_to_tree(scene)
	await wait_physics_frames(75)
	scene._input(_space())
	scene._input(_space())
	assert_eq(scene.requested, "res://scenes/trophy.tscn")
	Session.end_cup()
