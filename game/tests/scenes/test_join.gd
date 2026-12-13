extends TestCase


func test_track_choice_lands_in_the_session() -> void:
	var old: int = Session.track_index
	Session.select_track(1)
	assert_eq(Session.track_path, "res://tracks/forest.tscn")
	Session.select_track(Session.TRACKS.size())
	assert_eq(Session.track_index, 0, "wraps around")
	assert_eq(Session.track_path, "res://tracks/racetrack.tscn")
	Session.select_track(old)


func test_cup_runs_the_three_tracks_in_order() -> void:
	var old: int = Session.track_index
	Session.select_track(2)
	Session.start_cup()
	assert_true(Session.cup != null, "cup running")
	assert_eq(Session.track_path, "res://tracks/racetrack.tscn", "cup starts on the racetrack")
	Session.next_cup_race()
	assert_eq(Session.track_path, "res://tracks/forest.tscn")
	Session.next_cup_race()
	assert_eq(Session.track_path, "res://tracks/desert.tscn")
	Session.end_cup()
	assert_true(Session.cup == null, "cup over")
	assert_eq(Session.track_index, 2, "single-race choice is back")
	Session.select_track(old)


func _pad(scene: Node, dev: int, button: int) -> void:
	var e := InputEventJoypadButton.new()
	e.device = dev
	e.button_index = button
	e.pressed = true
	scene._input(e)


func _menu() -> Node:
	Session.roster = JoinRoster.new()
	var scene: Node = load("res://scenes/join.tscn").instantiate()
	add_to_tree(scene)
	return scene


func test_two_pages() -> void:
	var old_roster: JoinRoster = Session.roster
	var scene := _menu()
	assert_eq(scene.page, 0, "starts on the race page")
	_pad(scene, 0, JOY_BUTTON_A)
	assert_eq(scene.page, 1, "A goes on to the players")
	assert_eq(Session.roster.players.size(), 0, "nobody joined by going on")
	_pad(scene, 3, JOY_BUTTON_B)
	assert_eq(scene.page, 0, "B from a device that has not joined goes back")
	Session.roster = old_roster


func test_speed_row() -> void:
	var old_roster: JoinRoster = Session.roster
	var old_speed: int = Session.speed_class
	var scene := _menu()
	Session.speed_class = 0
	_pad(scene, 0, JOY_BUTTON_DPAD_DOWN)
	_pad(scene, 0, JOY_BUTTON_DPAD_DOWN)
	_pad(scene, 0, JOY_BUTTON_DPAD_RIGHT)
	assert_eq(Session.speed_class, 1, "tempo one step faster")
	Session.speed_class = old_speed
	Session.roster = old_roster


func test_each_player_edits_only_their_tile() -> void:
	var old_roster: JoinRoster = Session.roster
	var scene := _menu()
	_pad(scene, 0, JOY_BUTTON_A)
	_pad(scene, 0, JOY_BUTTON_A)  # pad 0 joins
	_pad(scene, 1, JOY_BUTTON_A)  # pad 1 joins
	assert_eq(Session.roster.players.size(), 2, "two players")
	var s0: PlayerSettings = Session.roster.players[0]["settings"]
	var s1: PlayerSettings = Session.roster.players[1]["settings"]
	_pad(scene, 0, JOY_BUTTON_DPAD_DOWN)  # view row
	_pad(scene, 0, JOY_BUTTON_DPAD_RIGHT)
	assert_eq(s0.view, PlayerSettings.View.HINTEN, "player 1 changed")
	assert_eq(s1.view, PlayerSettings.View.OBEN, "player 2 untouched")
	var before := s1.color
	_pad(scene, 1, JOY_BUTTON_DPAD_RIGHT)  # pad 1 on its colour row
	assert_true(s1.color != before and s1.color != s0.color, "colour changed, still unique")
	_pad(scene, 1, JOY_BUTTON_B)
	assert_eq(Session.roster.players.size(), 1, "B leaves")
	assert_eq(scene.page, 1, "still on the players page")
	Session.roster = old_roster


func test_fullscreen_toggle_target() -> void:
	assert_eq(Session.toggled_mode(DisplayServer.WINDOW_MODE_FULLSCREEN), DisplayServer.WINDOW_MODE_WINDOWED, "fullscreen -> window")
	assert_eq(Session.toggled_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN), DisplayServer.WINDOW_MODE_WINDOWED, "exclusive -> window")
	assert_eq(Session.toggled_mode(DisplayServer.WINDOW_MODE_WINDOWED), DisplayServer.WINDOW_MODE_FULLSCREEN, "window -> fullscreen")
	assert_eq(Session.toggled_mode(DisplayServer.WINDOW_MODE_MAXIMIZED), DisplayServer.WINDOW_MODE_FULLSCREEN, "maximized -> fullscreen")


func test_race_starts_when_everyone_is_ready() -> void:
	var old_roster: JoinRoster = Session.roster
	var scene := _menu()
	_pad(scene, 0, JOY_BUTTON_A)
	_pad(scene, 0, JOY_BUTTON_A)  # pad 0 joins
	_pad(scene, 1, JOY_BUTTON_A)  # pad 1 joins
	_pad(scene, 0, JOY_BUTTON_START)
	assert_true(not scene.started, "START alone does not start the race")
	_pad(scene, 0, JOY_BUTTON_A)
	assert_true(scene.is_ready(0), "A: player 1 is ready")
	assert_true(not scene.started, "player 2 is not ready yet")
	var s0: PlayerSettings = Session.roster.players[0]["settings"]
	var view := s0.view
	_pad(scene, 0, JOY_BUTTON_DPAD_DOWN)
	_pad(scene, 0, JOY_BUTTON_DPAD_RIGHT)
	assert_eq(s0.view, view, "settings locked while ready")
	_pad(scene, 0, JOY_BUTTON_B)
	assert_true(not scene.is_ready(0), "B takes back the ready")
	assert_eq(Session.roster.players.size(), 2, "and does not leave")
	_pad(scene, 0, JOY_BUTTON_A)
	_pad(scene, 1, JOY_BUTTON_A)
	assert_true(scene.started, "everyone ready: the race starts")
	Session.end_cup()
	Session.roster = old_roster
