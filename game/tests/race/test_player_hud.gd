extends TestCase


func _texts(hud: Control) -> String:
	var out := ""
	for c in hud.get_children():
		if c is Label:
			out += c.text + "\n"
	return out


func test_grace_countdown_shown_to_trailing_player() -> void:
	var frame := Control.new()
	frame.size = Vector2(960, 540)
	add_to_tree(frame)
	var hud := PlayerHud.new()
	frame.add_child(hud)
	hud.show_state(5, 8, 3, 5, false, false, -5.0, 23.4)
	assert_true(_texts(hud).contains("24"), "remaining seconds must be visible: %s" % _texts(hud))
	hud.show_state(1, 8, 5, 5, false, true, -5.0, 23.4)
	assert_true(not _texts(hud).contains("Noch"), "finished player needs no warning")


func test_no_time_shown() -> void:
	var frame := Control.new()
	frame.size = Vector2(960, 540)
	add_to_tree(frame)
	var hud := PlayerHud.new()
	frame.add_child(hud)
	hud.show_state(3, 8, 2, 5, false, false, -5.0)
	assert_true(not _texts(hud).contains(":"), "no time on screen: %s" % _texts(hud))


func test_center_text_fits_half_screen() -> void:
	var holder := Control.new()
	holder.size = Vector2(798, 900)
	add_to_tree(holder)
	var hud := PlayerHud.new()
	holder.add_child(hud)
	hud.size = Vector2(798, 900)
	hud.show_state(3, 8, 1, 5, true, false, -5.0)
	await wait_physics_frames(2)
	var c: Label = hud._center
	assert_eq(c.text, "FALSCHE RICHTUNG!", "wrong way shown")
	assert_true(c.position.x >= 0.0 and c.position.x + c.size.x <= 798.5, "inside its view: x %f w %f" % [c.position.x, c.size.x])


func _sticker_hud(view := Vector2(960, 540)) -> PlayerHud:
	var holder := Control.new()
	holder.size = view
	add_to_tree(holder)
	var hud := PlayerHud.new()
	hud.color = Color("#2f7bff")
	holder.add_child(hud)
	hud.size = view
	return hud


func test_sticker_hud_shows_lap_place_and_ammo() -> void:
	var hud := _sticker_hud()
	hud.show_state(3, 8, 3, 5, false, false, -5.0, 0.0, PickupField.Item.ROCKET, 0.7)
	assert_eq(hud.lap_text(), "3/5", "only the flag and 3/5, no word")
	assert_eq(hud.place_text(), "3", "place number")
	assert_eq(hud.ammo_count(), 21, "paint left in the bucket: 0.7 of 30")
	assert_true(not _texts(hud).contains("RUNDE"), "no 'Runde' any more")


func test_triple_rocket_shows_how_many_are_left() -> void:
	var hud := _sticker_hud()
	hud.show_state(3, 8, 3, 5, false, false, -5.0, 0.0, PickupField.Item.TRIPLE, 0.7, -1.0, 2)
	assert_eq(hud.charges_text(), "×2")
	hud.show_state(3, 8, 3, 5, false, false, -5.0, 0.0, PickupField.Item.ROCKET, 0.7, -1.0, 0)
	assert_eq(hud.charges_text(), "", "nothing for a single item")


func test_place_number_slides_up_when_overtaking() -> void:
	var hud := _sticker_hud()
	hud.show_state(3, 8, 1, 5, false, false, -5.0)
	hud.show_state(2, 8, 1, 5, false, false, -5.0)
	assert_true(hud.is_sliding(), "the number moves")
	assert_eq(hud.slide_dir(), -1, "up when overtaking")
	hud.advance(0.4)
	assert_true(not hud.is_sliding(), "and settles after 0.32 s")
	assert_eq(hud.place_text(), "2", "new place shown")
	hud.show_state(4, 8, 1, 5, false, false, -5.0)
	assert_eq(hud.slide_dir(), 1, "down when overtaken")


func test_stickers_fit_a_quarter_view() -> void:
	var view := Vector2(958, 538)
	var hud := _sticker_hud(view)
	hud.show_state(8, 8, 5, 5, false, false, -5.0, 0.0, PickupField.Item.SHIELD, 1.0)
	await wait_physics_frames(2)
	for r: Rect2 in hud.sticker_rects():
		assert_true(r.position.x >= 0.0 and r.position.y >= 0.0 and r.end.x <= view.x and r.end.y <= view.y,
			"inside the view: %s" % r)
