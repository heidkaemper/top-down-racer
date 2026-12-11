extends Control
## Results: podium and list; cup shows standings next. Presses in the first second ignored.

const INPUT_LOCK := 1.0
const PODIUM_COLORS := [Color("#ffd23f"), Color("#dfe6f0"), Color("#e3a26a")]
const PODIUM_HEIGHTS := [300, 220, 160]

## last accepted press; read by tests
var requested := ""
## cup standings page
var showing_standings := false
var _age := 0.0
var _page: Control


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(MenuKit.background())
	_show_race()
	add_child(ScreenshotOnArgs.new())
	Audio.listeners.clear()
	Audio.play_music("menu")


func _track_name() -> String:
	var cup: Cup = Session.cup
	var k: int = cup.track_index() if cup else Session.track_index
	return Session.TRACKS[k]["name"].to_upper()


func _new_page() -> Control:
	if _page:
		remove_child(_page)
		_page.queue_free()
	_page = Control.new()
	_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page)
	return _page


func _show_race() -> void:
	var page := _new_page()
	var cup: Cup = Session.cup
	var head := "ERGEBNIS · " + _track_name()
	if cup:
		head = "CUP · RENNEN %d VON %d · %s" % [cup.race_index + 1, Cup.TRACKS.size(), _track_name()]
	page.add_child(_podium())
	var list := _list_box(Vector2(1010, 170))
	page.add_child(list)
	var k := 0
	for r in Session.last_results:
		var pts := ""
		if cup:
			pts = "+%d" % (Cup.POINTS[k] if k < Cup.POINTS.size() else 0)
		list.add_child(_row("%d." % r["position"], r["color"], r["name"], r["is_human"], pts))
		k += 1
	page.add_child(MenuKit.title(head))
	if cup:
		page.add_child(MenuKit.hint_bar([["A", "Cup-Wertung"], ["B", "Cup beenden"]]))
	else:
		page.add_child(MenuKit.hint_bar([["A", "Nochmal"], ["B", "Spieler ändern"]]))


func _show_standings() -> void:
	showing_standings = true
	var cup: Cup = Session.cup
	var page := _new_page()
	var list := _list_box(Vector2(560, 170))
	page.add_child(list)
	for e in cup.standings():
		var pos: String = "👑" if e["rank"] == 1 else "%d." % e["rank"]
		list.add_child(_row(pos, e["color"], e["name"], e["is_human"], str(e["total"])))
	page.add_child(MenuKit.title("CUP-WERTUNG · RENNEN %d VON %d" % [cup.race_index + 1, Cup.TRACKS.size()]))
	var next := "Zur Siegerehrung" if cup.is_last_race() else "Nächstes Rennen"
	page.add_child(MenuKit.hint_bar([["A", next], ["B", "Cup beenden"]]))


func _list_box(at: Vector2) -> VBoxContainer:
	var list := VBoxContainer.new()
	list.position = at
	list.custom_minimum_size = Vector2(800, 0)
	list.add_theme_constant_override("separation", 9)
	return list


## place, colour dot, name ("DU" for players), points
func _row(pos: String, color: Color, name: String, human: bool, points: String) -> Control:
	var p := MenuKit.panel(Color.WHITE if human else Color(1, 1, 1, 0.86), 20, Vector2(22, 4), 4, 6 if human else 0)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	p.add_child(h)
	var pl := MenuKit.text(pos, 28)
	pl.custom_minimum_size.x = 60
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	h.add_child(pl)
	var dot := Panel.new()
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(16)
	b.set_border_width_all(3)
	b.border_color = MenuKit.INK
	dot.add_theme_stylebox_override("panel", b)
	dot.custom_minimum_size = Vector2(28, 28)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(dot)
	var nl := MenuKit.text(name, 28)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	h.add_child(nl)
	if human:
		var tag := MenuKit.panel(MenuKit.YELLOW, 14, Vector2(10, 0), 0, 0)
		tag.add_child(MenuKit.text("DU", 18))
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(tag)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(fill)
	if points != "":
		h.add_child(MenuKit.text(points, 28))
	return MenuKit.tilted(p, 0.0, 1.02) if human else p


## order 2 - 1 - 3
func _podium() -> Control:
	var row := HBoxContainer.new()
	row.position = Vector2(110, 220)
	row.custom_minimum_size = Vector2(800, 700)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	var res := Session.last_results
	for k in [1, 0, 2]:
		if k >= res.size():
			continue
		var r: Dictionary = res[k]
		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_END
		col.add_theme_constant_override("separation", -34)
		col.custom_minimum_size = Vector2(250, 700)
		var car := CenterContainer.new()
		car.add_child(UiStyle.car_preview(r["color"], Vector2i(240, 150)))
		col.add_child(car)
		var block := MenuKit.panel(PODIUM_COLORS[k], 18, Vector2(0, 0), 6, 9)
		block.custom_minimum_size = Vector2(250, PODIUM_HEIGHTS[k])
		var n := MenuKit.text(str(k + 1), 110, Color.WHITE, true)
		n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		block.add_child(n)
		col.add_child(block)
		var who := MenuKit.text(r["name"], 26, r["color"], true)
		col.add_child(who)
		row.add_child(col)
	return row


func _process(delta: float) -> void:
	_age += delta


func _input(event: InputEvent) -> void:
	if _age < INPUT_LOCK:
		return
	var again := false
	var back := false
	if event is InputEventKey and event.pressed and not event.echo:
		again = event.physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]
		back = event.physical_keycode == KEY_ESCAPE
	elif event is InputEventJoypadButton and event.pressed:
		again = event.button_index in [JOY_BUTTON_A, JOY_BUTTON_START]
		back = event.button_index == JOY_BUTTON_B
	if again:
		Audio.play_ui("ui_confirm")
		if Session.cup == null:
			_go("res://scenes/race.tscn")
		elif not showing_standings:
			_show_standings()
		elif Session.cup.is_last_race():
			_go("res://scenes/trophy.tscn")
		else:
			Session.next_cup_race()
			_go("res://scenes/race.tscn")
	elif back:
		Audio.play_ui("ui_back")
		Session.end_cup()
		_go("res://scenes/join.tscn")


func _go(path: String) -> void:
	requested = path
	if get_tree().current_scene == self:
		get_tree().change_scene_to_file(path)
