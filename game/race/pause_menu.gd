class_name PauseMenu
extends CanvasLayer
## pause menu; runs while the tree is paused

signal resume_requested

const ENTRIES := ["Weiter", "Einstellungen", "Neustart", "Zurück zum Menü", "Spiel beenden"]

## settings change live
var roster: JoinRoster

var _entries: VBoxContainer
var _list_hints: Control
var _controls_hints: Control
var _index := 0
var _stick_ready := true
var _list: Control
var _controls: CenterContainer
var _controls_row: HBoxContainer
var _options: Array[PlayerOptions] = []
var _axis_ready := {}  # "device:axis" -> back near centre


func _init() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.16, 0.12, 0.23, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_list = center
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -26)
	center.add_child(col)
	var title := MenuKit.panel(MenuKit.YELLOW, 16, Vector2(40, 4))
	title.add_child(MenuKit.text("PAUSE", 58))
	title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var title_box := MenuKit.tilted(title, -3.0)
	title_box.z_index = 1
	col.add_child(title_box)
	var card := MenuKit.panel(Color.WHITE, 26, Vector2(46, 50), 6, 10)
	card.custom_minimum_size = Vector2(640, 0)
	col.add_child(card)
	_entries = VBoxContainer.new()
	_entries.add_theme_constant_override("separation", 16)
	card.add_child(_entries)
	_list_hints = MenuKit.hint_bar([["A", "Auswählen"], ["B", "Weiterfahren"]])
	add_child(_list_hints)
	_controls = CenterContainer.new()
	_controls.set_anchors_preset(Control.PRESET_FULL_RECT)
	_controls.visible = false
	add_child(_controls)
	var ccol := VBoxContainer.new()
	ccol.add_theme_constant_override("separation", 30)
	_controls.add_child(ccol)
	var ctitle := MenuKit.panel(MenuKit.YELLOW, 16, Vector2(40, 4))
	ctitle.add_child(MenuKit.text("EINSTELLUNGEN", 52))
	ctitle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ccol.add_child(MenuKit.tilted(ctitle, -3.0))
	_controls_row = HBoxContainer.new()
	_controls_row.add_theme_constant_override("separation", 30)
	_controls_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ccol.add_child(_controls_row)
	_controls_hints = MenuKit.hint_bar([["+", "Jeder mit seinem eigenen Gamepad"], ["B", "Zurück"]])
	_controls_hints.visible = false
	add_child(_controls_hints)


func open() -> void:
	Audio.play_ui("pause_open")
	_index = 0
	visible = true
	_refresh()


func close() -> void:
	if visible:
		Audio.play_ui("pause_close")
	_show_controls(false)
	visible = false
	if roster:
		roster.save()


func controls_open() -> bool:
	return _controls.visible


func _show_controls(on: bool) -> void:
	_controls.visible = on
	_list.visible = not on
	_controls_hints.visible = on
	_list_hints.visible = not on
	if not on:
		return
	for c in _controls_row.get_children():
		c.queue_free()
	_options.clear()
	if roster == null:
		return
	for i in roster.players.size():
		var p: Dictionary = roster.players[i]
		if not p.has("settings"):
			p["settings"] = PlayerSettings.new()
		var panel := MenuKit.panel(Color.WHITE, 26, Vector2(0, 0), 6, 10)
		panel.custom_minimum_size = Vector2(400, 0)
		_controls_row.add_child(panel)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 10)
		panel.add_child(box)
		var head := PanelContainer.new()
		var hb := StyleBoxFlat.new()
		hb.bg_color = p["color"]
		hb.corner_radius_top_left = 20
		hb.corner_radius_top_right = 20
		hb.border_width_bottom = 5
		hb.border_color = MenuKit.INK
		hb.content_margin_left = 20
		hb.content_margin_top = 10
		hb.content_margin_bottom = 10
		head.add_theme_stylebox_override("panel", hb)
		var hl := MenuKit.text(String(p["name"]).to_upper(), 32, Color.WHITE, true)
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		head.add_child(hl)
		box.add_child(head)
		var o := PlayerOptions.new()
		var m := MarginContainer.new()
		for side in ["left", "right", "bottom"]:
			m.add_theme_constant_override("margin_" + side, 16)
		box.add_child(m)
		m.add_child(o)
		var dev: DeviceRef = p["device"]
		o.setup(p["settings"], dev.kind == DeviceRef.Kind.KEYBOARD)
		_options.append(o)


## each device edits its own
func _controls_input(event: InputEvent) -> void:
	var dev: DeviceRef
	var act := ""
	if event is InputEventKey and event.pressed and not event.echo:
		dev = DeviceRef.keyboard()
		match event.physical_keycode:
			KEY_UP, KEY_W: act = "up"
			KEY_DOWN, KEY_S: act = "down"
			KEY_LEFT, KEY_A: act = "left"
			KEY_RIGHT, KEY_D: act = "right"
			KEY_ESCAPE: act = "back"
	elif event is InputEventJoypadButton and event.pressed:
		dev = DeviceRef.joypad(event.device)
		match event.button_index:
			JOY_BUTTON_DPAD_UP: act = "up"
			JOY_BUTTON_DPAD_DOWN: act = "down"
			JOY_BUTTON_DPAD_LEFT: act = "left"
			JOY_BUTTON_DPAD_RIGHT: act = "right"
			JOY_BUTTON_B, JOY_BUTTON_START: act = "back"
	elif event is InputEventJoypadMotion and (event.axis == JOY_AXIS_LEFT_X or event.axis == JOY_AXIS_LEFT_Y):
		dev = DeviceRef.joypad(event.device)
		var key := "%d:%d" % [event.device, event.axis]
		if absf(event.axis_value) < 0.3:
			_axis_ready[key] = true
		elif absf(event.axis_value) >= 0.6 and _axis_ready.get(key, true):
			_axis_ready[key] = false
			if event.axis == JOY_AXIS_LEFT_X:
				act = "right" if event.axis_value > 0.0 else "left"
			else:
				act = "down" if event.axis_value > 0.0 else "up"
	if act == "":
		return
	get_viewport().set_input_as_handled()
	if act == "back":
		Audio.play_ui("ui_back")
		if roster:
			roster.save()
		_show_controls(false)
		_refresh()
		return
	if roster == null:
		return
	for i in roster.players.size():
		if i < _options.size() and JoinRoster._same(roster.players[i]["device"], dev):
			var o := _options[i]
			var changed := o.move(-1 if act == "up" else 1) if act in ["up", "down"] else o.change(-1 if act == "left" else 1)
			if changed:
				Audio.play_ui("ui_move")


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _controls.visible:
		_controls_input(event)
		return
	var move := 0
	var confirm := false
	var back := false
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_UP, KEY_W:
				move = -1
			KEY_DOWN, KEY_S:
				move = 1
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				confirm = true
			KEY_ESCAPE:
				back = true
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_DPAD_UP:
				move = -1
			JOY_BUTTON_DPAD_DOWN:
				move = 1
			JOY_BUTTON_A:
				confirm = true
			JOY_BUTTON_B, JOY_BUTTON_START:
				back = true
	elif event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_Y:
		if absf(event.axis_value) < 0.3:
			_stick_ready = true
		elif _stick_ready:
			_stick_ready = false
			move = 1 if event.axis_value > 0.0 else -1
	if move != 0:
		Audio.play_ui("ui_move")
		_index = posmod(_index + move, ENTRIES.size())
		_refresh()
	if back:
		get_viewport().set_input_as_handled()
		resume_requested.emit()
	elif confirm:
		get_viewport().set_input_as_handled()
		_choose()


func _choose() -> void:
	if _index > 0:
		Audio.play_ui("ui_confirm")
	if _index > 1 and roster:
		roster.save()
	match _index:
		0:
			resume_requested.emit()
		1:
			_show_controls(true)
		2:
			get_tree().paused = false
			get_tree().change_scene_to_file("res://scenes/race.tscn")
		3:
			get_tree().paused = false
			Session.end_cup()  # ends a running cup
			get_tree().change_scene_to_file("res://scenes/join.tscn")
		4:
			get_tree().quit()


func _refresh() -> void:
	for c in _entries.get_children():
		_entries.remove_child(c)
		c.queue_free()
	for i in ENTRIES.size():
		var on := i == _index
		var p := MenuKit.panel(MenuKit.YELLOW if on else MenuKit.CREAM, 40, Vector2(30, 12), 5, 7 if on else 0)
		p.add_child(MenuKit.text(ENTRIES[i], 38))
		_entries.add_child(MenuKit.tilted(p, -1.5, 1.04) if on else p)
