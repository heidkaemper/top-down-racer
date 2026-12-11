extends Control
## Start menu: page 1 race settings, page 2 players join and get ready.

enum Page { RACE, PLAYERS }
const RACE_ROWS := 4  # mode, track, speed, bots
const MODE_ROW := 0
const TRACK_ROW := 1
const SPEED_ROW := 2
const BOTS_ROW := 3

var page := Page.RACE
## also read by tests
var started := false

var _row := 0
var _race_page: Control
var _players_page: Control
var _rows_box: VBoxContainer
var _tile_row: HBoxContainer
var _options: Array[PlayerOptions] = []
var _tiles_key := "-"  # roster + colours currently shown
var _stick_ready := {}  # "device:axis" -> back near centre
var _ready_devs := {}  # device key -> confirmed "Bereit"


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(MenuKit.background())
	_build_race_page()
	_build_players_page()
	add_child(ScreenshotOnArgs.new())
	Audio.play_music("menu")
	_show_page(Page.RACE)


func _page() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _build_race_page() -> void:
	_race_page = _page()
	_rows_box = VBoxContainer.new()
	_rows_box.position = Vector2(110, 200)
	_rows_box.custom_minimum_size = Vector2(1700, 0)
	_rows_box.add_theme_constant_override("separation", 22)
	_race_page.add_child(_rows_box)
	_race_page.add_child(MenuKit.title("RENNEN"))
	_race_page.add_child(MenuKit.hint_bar([["A", "Weiter zu den Spielern"], ["+", "Auswählen"]]))


func _build_players_page() -> void:
	_players_page = _page()
	_tile_row = HBoxContainer.new()
	_tile_row.position = Vector2(56, 190)
	_tile_row.size = Vector2(1808, 770)
	_tile_row.add_theme_constant_override("separation", 36)
	_players_page.add_child(_tile_row)
	_players_page.add_child(MenuKit.title("SPIELER"))
	_players_page.add_child(MenuKit.hint_bar([["A", "Mitmachen · Bereit"], ["B", "Zurück · Aussteigen"]]))


func _show_page(p: Page) -> void:
	page = p
	_race_page.visible = p == Page.RACE
	_players_page.visible = p == Page.PLAYERS
	_refresh()


# ------------------------------------------------------------------ input

func _input(event: InputEvent) -> void:
	var dev: DeviceRef
	var act := ""
	if event is InputEventKey and event.pressed and not event.echo:
		dev = DeviceRef.keyboard()
		match event.physical_keycode:
			KEY_SPACE:
				act = "confirm"
			KEY_ENTER, KEY_KP_ENTER:
				act = "start"
			KEY_ESCAPE:
				act = "back"
			KEY_A, KEY_LEFT:
				act = "left"
			KEY_D, KEY_RIGHT:
				act = "right"
			KEY_W, KEY_UP:
				act = "up"
			KEY_S, KEY_DOWN:
				act = "down"
	elif event is InputEventJoypadButton and event.pressed:
		dev = DeviceRef.joypad(event.device)
		match event.button_index:
			JOY_BUTTON_A:
				act = "confirm"
			JOY_BUTTON_B:
				act = "back"
			JOY_BUTTON_START:
				act = "start"
			JOY_BUTTON_DPAD_LEFT:
				act = "left"
			JOY_BUTTON_DPAD_RIGHT:
				act = "right"
			JOY_BUTTON_DPAD_UP:
				act = "up"
			JOY_BUTTON_DPAD_DOWN:
				act = "down"
	elif event is InputEventJoypadMotion:
		dev = DeviceRef.joypad(event.device)
		act = _stick(event)
	if act == "":
		return
	if page == Page.RACE:
		_race_action(act)
	else:
		_players_action(act, dev)
	_refresh()


## one step per push, re-arm at centre
func _stick(e: InputEventJoypadMotion) -> String:
	if e.axis != JOY_AXIS_LEFT_X and e.axis != JOY_AXIS_LEFT_Y:
		return ""
	var key := "%d:%d" % [e.device, e.axis]
	if absf(e.axis_value) < 0.3:
		_stick_ready[key] = true
		return ""
	if absf(e.axis_value) < 0.6 or not _stick_ready.get(key, true):
		return ""
	_stick_ready[key] = false
	if e.axis == JOY_AXIS_LEFT_X:
		return "right" if e.axis_value > 0.0 else "left"
	return "down" if e.axis_value > 0.0 else "up"


func _race_action(act: String) -> void:
	match act:
		"up", "down":
			var d := -1 if act == "up" else 1
			var old := _row
			_row = clampi(_row + d, 0, RACE_ROWS - 1)
			if _row == TRACK_ROW and Session.cup_mode:  # cup has a fixed order
				_row = clampi(_row + d, 0, RACE_ROWS - 1)
				if _row == TRACK_ROW:
					_row = old
			if _row != old:
				Audio.play_ui("ui_move")
		"left", "right":
			_change_race(-1 if act == "left" else 1)
		"confirm", "start":
			Audio.play_ui("ui_confirm")
			_show_page(Page.PLAYERS)


func _change_race(d: int) -> void:
	match _row:
		MODE_ROW:
			Session.cup_mode = not Session.cup_mode
		TRACK_ROW:
			if Session.cup_mode:
				return
			Session.select_track(Session.track_index + d)
		SPEED_ROW:
			var s := clampi(Session.speed_class + d, 0, SpeedClass.NAMES.size() - 1)
			if s == Session.speed_class:
				return
			Session.speed_class = s
		BOTS_ROW:
			var b := clampi(Session.bot_level + d, 0, 2)
			if b == Session.bot_level:
				return
			Session.bot_level = b as BotDriver.Level
	Audio.play_ui("ui_move")


func _players_action(act: String, dev: DeviceRef) -> void:
	var roster: JoinRoster = Session.roster
	var idx := _index_of(dev)
	match act:
		"confirm", "start":
			if idx < 0:
				if roster.join(dev):
					Audio.play_ui("join")
			elif not _ready_devs.has(_key(dev)):
				_ready_devs[_key(dev)] = true
				Audio.play_ui("ui_confirm")
				if _all_ready():
					_start()
		"back":
			if _ready_devs.has(_key(dev)):
				_ready_devs.erase(_key(dev))
				Audio.play_ui("ui_back")
			elif idx >= 0:
				roster.leave(dev)
				Audio.play_ui("ui_back")
			else:
				Audio.play_ui("ui_back")
				_show_page(Page.RACE)
		"up", "down", "left", "right":
			if idx < 0 or idx >= _options.size() or _ready_devs.has(_key(dev)):
				return
			var o := _options[idx]
			var changed := o.move(-1 if act == "up" else 1) if act in ["up", "down"] else o.change(-1 if act == "left" else 1)
			if changed:
				Audio.play_ui("ui_move")


func _index_of(dev: DeviceRef) -> int:
	var players: Array[Dictionary] = Session.roster.players
	for i in players.size():
		if JoinRoster._same(players[i]["device"], dev):
			return i
	return -1


static func _key(dev: DeviceRef) -> String:
	return "%d:%d" % [dev.kind, dev.joy_id if dev.kind == DeviceRef.Kind.JOYPAD else 0]


func is_ready(i: int) -> bool:
	var players: Array[Dictionary] = Session.roster.players
	return i < players.size() and _ready_devs.has(_key(players[i]["device"]))


func _all_ready() -> bool:
	var players: Array[Dictionary] = Session.roster.players
	if players.is_empty():
		return false
	for i in players.size():
		if not is_ready(i):
			return false
	return true


func _start() -> void:
	if started:
		return
	started = true
	Session.roster.save()
	Session.end_cup()
	if Session.cup_mode:
		Session.start_cup()
	if get_tree().current_scene == self:
		get_tree().change_scene_to_file("res://scenes/race.tscn")


# ---------------------------------------------------------------- display

func _refresh() -> void:
	if page == Page.RACE:
		_refresh_race()
	else:
		_refresh_players()


func _refresh_race() -> void:
	for c in _rows_box.get_children():
		_rows_box.remove_child(c)
		c.queue_free()
	var cup: bool = Session.cup_mode
	_add_row(MODE_ROW, "Modus", MenuKit.pills(["Einzelrennen", "Cup"], 1 if cup else 0))
	_add_row(TRACK_ROW, "Strecken" if cup else "Strecke", _track_cards(cup))
	_add_row(SPEED_ROW, "Tempo", MenuKit.pills(SpeedClass.NAMES, Session.speed_class, ["75 %", "88 %", "100 %"]))
	_add_row(BOTS_ROW, "Bots", MenuKit.pills(Session.LEVEL_NAMES, Session.bot_level, ["★", "★★", "★★★"]))


func _add_row(i: int, key: String, content: Control) -> void:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", MenuKit.focus_box(i == _row))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 30)
	row.add_child(h)
	var k := MenuKit.text(key, 40, Color.WHITE, true)
	k.custom_minimum_size.x = 260
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	k.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(k)
	content.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(content)
	_rows_box.add_child(row)


## cup: all three in order
func _track_cards(cup: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 34)
	for k in Session.TRACKS.size():
		var on := cup or k == Session.track_index
		var card := PanelContainer.new()
		var b := MenuKit.box(Color.WHITE, 22, 8 if on else 6, 9, MenuKit.YELLOW if on else MenuKit.INK)
		card.add_theme_stylebox_override("panel", b)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		card.add_child(v)
		var pic := TextureRect.new()
		pic.texture = load("res://assets/ui/track_%s.png" % Session.TRACKS[k]["path"].get_file().get_basename())
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.custom_minimum_size = Vector2(300, 150)
		v.add_child(pic)
		v.add_child(MenuKit.text(Session.TRACKS[k]["name"], 32))
		if cup:
			var order := MenuKit.panel(MenuKit.YELLOW, 30, Vector2(14, 0), 4, 0)
			order.add_child(MenuKit.text(str(k + 1), 28))
			order.position = Vector2(12, 12)
			pic.add_child(order)
		if on:
			row.add_child(MenuKit.tilted(card, -2.0, 1.07))
		else:
			card.modulate.a = 0.8
			row.add_child(card)
	return row


func _refresh_players() -> void:
	var players: Array[Dictionary] = Session.roster.players
	var key := ""
	for p in players:
		var dev: DeviceRef = p["device"]
		key += "%s:%d:%d:%d:%s|" % [p["name"], dev.kind, dev.joy_id, (p["settings"] as PlayerSettings).color,
			_ready_devs.has(_key(dev))]
	if key != _tiles_key:  # rebuilding previews is expensive
		_tiles_key = key
		_rebuild_tiles(players)
	for o in _options:
		o.refresh()


func _rebuild_tiles(players: Array[Dictionary]) -> void:
	var rows: Array[int] = []
	for o in _options:
		rows.append(o.row)
	_options.clear()
	for c in _tile_row.get_children():
		_tile_row.remove_child(c)
		c.queue_free()
	for i in JoinRoster.MAX_PLAYERS:
		if i < players.size():
			_tile_row.add_child(_player_tile(i, players[i], rows[i] if i < rows.size() else 0))
		else:
			_tile_row.add_child(_empty_tile())


func _player_tile(i: int, p: Dictionary, row: int) -> Control:
	var dev: DeviceRef = p["device"]
	var kb := dev.kind == DeviceRef.Kind.KEYBOARD
	var col: Color = p["color"]
	var tile := PanelContainer.new()
	var b := MenuKit.box(Color.WHITE, 26, 6, 10)
	tile.add_theme_stylebox_override("panel", b)
	tile.custom_minimum_size = Vector2(425, 760)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	tile.add_child(v)
	var head := PanelContainer.new()
	var hb := StyleBoxFlat.new()
	hb.bg_color = col
	hb.corner_radius_top_left = 20
	hb.corner_radius_top_right = 20
	hb.border_width_bottom = 5
	hb.border_color = MenuKit.INK
	hb.content_margin_left = 20
	hb.content_margin_right = 16
	hb.content_margin_top = 10
	hb.content_margin_bottom = 10
	head.add_theme_stylebox_override("panel", hb)
	var hh := HBoxContainer.new()
	head.add_child(hh)
	var name := MenuKit.text(String(p["name"]).to_upper(), 34, Color.WHITE, true)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hh.add_child(name)
	var chip := MenuKit.panel(Color(1, 1, 1, 0.88), 20, Vector2(14, 2), 0, 0)
	chip.add_child(MenuKit.text("Tastatur" if kb else "Pad %d" % (dev.joy_id + 1), 20))
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hh.add_child(chip)
	v.add_child(head)
	var car_area := PanelContainer.new()
	var cb := StyleBoxFlat.new()
	cb.bg_color = MenuKit.CREAM
	car_area.add_theme_stylebox_override("panel", cb)
	car_area.custom_minimum_size = Vector2(0, 210)
	var center := CenterContainer.new()
	car_area.add_child(center)
	center.add_child(UiStyle.car_preview(col, Vector2i(340, 200)))
	v.add_child(car_area)
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 16)
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(pad)
	var o := PlayerOptions.new()
	pad.add_child(o)
	o.setup(p["settings"], kb, Session.roster, i)
	o.row = row
	o.refresh()
	_options.append(o)
	var ready := _ready_devs.has(_key(dev))
	if ready:
		o.locked = true
		o.refresh()
	var foot := MarginContainer.new()
	for side in ["left", "right", "bottom"]:
		foot.add_theme_constant_override("margin_" + side, 18)
	foot.add_child(_ready_badge(ready, kb))
	v.add_child(foot)
	return tile


## "BEREIT!" sticker or get-ready hint
func _ready_badge(ready: bool, keyboard: bool) -> Control:
	if ready:
		var on := MenuKit.panel(MenuKit.GREEN, 22, Vector2(0, 8), 5, 6)
		on.add_child(MenuKit.text("BEREIT!", 38, Color.WHITE, true))
		return MenuKit.tilted(on, -3.0)
	var off := MenuKit.panel(Color(1, 1, 1, 0.9), 22, Vector2(0, 8), 4, 0)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 12)
	off.add_child(h)
	if keyboard:
		h.add_child(MenuKit.text("Leertaste", 26))
	else:
		h.add_child(MenuKit.glyph("A"))
	h.add_child(MenuKit.text("Bereit?", 30))
	return off


func _empty_tile() -> Control:
	var tile := PanelContainer.new()
	var b := MenuKit.box(Color(1, 1, 1, 0.5), 26, 5, 0, Color(0.165, 0.118, 0.227, 0.45))
	tile.add_theme_stylebox_override("panel", b)
	tile.custom_minimum_size = Vector2(425, 760)
	var center := CenterContainer.new()
	tile.add_child(center)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	center.add_child(v)
	var a := MenuKit.panel(MenuKit.GREEN, 60, Vector2(0, 0), 6, 0)
	a.custom_minimum_size = Vector2(118, 118)
	var al := MenuKit.text("A", 62, Color.WHITE, true)
	al.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	a.add_child(al)
	var holder := CenterContainer.new()
	holder.add_child(a)
	v.add_child(holder)
	a.pivot_offset = Vector2(59, 59)
	var tw := a.create_tween().set_loops()
	tw.tween_property(a, "scale", Vector2.ONE * 1.08, 0.7).set_trans(Tween.TRANS_SINE)
	tw.tween_property(a, "scale", Vector2.ONE, 0.7).set_trans(Tween.TRANS_SINE)
	v.add_child(MenuKit.text("Drücke A", 34))
	var kbl := MenuKit.text("oder Leertaste", 22)
	kbl.modulate.a = 0.7
	v.add_child(kbl)
	return tile
