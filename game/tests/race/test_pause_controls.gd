extends TestCase


func _pad(menu: PauseMenu, dev: int, button: int) -> void:
	var e := InputEventJoypadButton.new()
	e.device = dev
	e.button_index = button
	e.pressed = true
	menu._input(e)


func test_player_changes_own_steering_in_pause() -> void:
	var r := JoinRoster.new()
	r.join(DeviceRef.joypad(0))
	r.join(DeviceRef.joypad(1))
	var menu := PauseMenu.new()
	menu.roster = r
	add_to_tree(menu)
	menu.open()
	_pad(menu, 0, JOY_BUTTON_DPAD_DOWN)  # controls ("Steuerung")
	_pad(menu, 0, JOY_BUTTON_A)
	assert_true(menu.controls_open(), "controls page open")
	_pad(menu, 1, JOY_BUTTON_DPAD_RIGHT)  # pad 1 switches its view
	assert_eq((r.players[1]["settings"] as PlayerSettings).view, PlayerSettings.View.HINTEN, "player 2 changed")
	assert_eq((r.players[0]["settings"] as PlayerSettings).view, PlayerSettings.View.OBEN, "player 1 untouched")
	_pad(menu, 0, JOY_BUTTON_B)
	assert_true(not menu.controls_open(), "B goes back to the list")
	assert_true(menu.visible, "still paused")
	menu.close()
