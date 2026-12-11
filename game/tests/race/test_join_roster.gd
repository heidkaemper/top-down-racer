extends TestCase

const Fake := preload("res://tests/fakes/fake_input_source.gd")


func test_keyboard_joins_once() -> void:
	var r := JoinRoster.new()
	assert_true(r.join(DeviceRef.keyboard()), "first join")
	assert_true(not r.join(DeviceRef.keyboard()), "second keyboard join refused")
	assert_eq(r.players.size(), 1, "one player")


func test_max_four() -> void:
	var r := JoinRoster.new()
	for i in 5:
		r.join(DeviceRef.joypad(i))
	assert_eq(r.players.size(), 4, "four players max")


func test_inputs_are_separate() -> void:
	var r := JoinRoster.new()
	r.join(DeviceRef.keyboard())
	r.join(DeviceRef.joypad(0))
	var src := Fake.new()
	src.joypads = [0]
	src.keys[KEY_W] = true
	assert_almost(r.input_for(0, src).throttle, 1.0, 0.001, "keyboard player")
	assert_almost(r.input_for(1, src).throttle, 0.0, 0.001, "pad player ignores keyboard")


func test_disconnected_pad_is_neutral() -> void:
	var r := JoinRoster.new()
	r.join(DeviceRef.joypad(0))
	var src := Fake.new()
	src.axes[Vector2i(0, JOY_AXIS_TRIGGER_RIGHT)] = 1.0
	assert_almost(r.input_for(0, src).throttle, 0.0, 0.001, "disconnected → neutral")
	src.joypads = [0]
	assert_almost(r.input_for(0, src).throttle, 1.0, 0.001, "reconnected → input again")


const CFG := "user://test_players.cfg"


func _clean() -> void:
	if FileAccess.file_exists(CFG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CFG))


func _colors(r: JoinRoster) -> Array:
	var out := []
	for p in r.players:
		out.append((p["settings"] as PlayerSettings).color)
	return out


func test_colours_unique_and_cycle_skips_taken() -> void:
	var r := JoinRoster.new()
	for i in 4:
		r.join(DeviceRef.joypad(i))
	var c := _colors(r)
	for i in c.size():
		assert_true(c.count(c[i]) == 1, "unique colours: %s" % [c])
	assert_eq(r.players[0]["color"], CarModel.PALETTE[c[0]], "colour value in sync")
	r.cycle_color(0, 1)
	var after := _colors(r)
	assert_true(after[0] != c[0] and not (after[0] in c), "skips taken colours: %s -> %s" % [c, after])
	r.leave(DeviceRef.joypad(1))
	r.join(DeviceRef.joypad(7))
	var again := _colors(r)
	for i in again.size():
		assert_true(again.count(again[i]) == 1, "still unique after leave/join: %s" % [again])


func test_settings_saved_and_loaded() -> void:
	_clean()
	var r := JoinRoster.new()
	r.settings_path = CFG
	r.join(DeviceRef.joypad(0))
	var s: PlayerSettings = r.players[0]["settings"]
	s.color = 5
	s.view = PlayerSettings.View.HINTEN
	s.assist = true
	r.save()
	var r2 := JoinRoster.new()
	r2.settings_path = CFG
	r2.join(DeviceRef.joypad(3))
	var t: PlayerSettings = r2.players[0]["settings"]
	assert_eq(t.color, 5, "colour back")
	assert_eq(t.view, PlayerSettings.View.HINTEN, "view back")
	assert_true(t.assist, "assist back")
	_clean()


func test_missing_file_gives_defaults() -> void:
	_clean()
	var s := PlayerSettings.load_slot(CFG, 0)
	assert_eq(s.view, PlayerSettings.View.OBEN, "top-down by default")
	assert_true(not s.assist, "assist off")
	_clean()
