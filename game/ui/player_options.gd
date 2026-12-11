class_name PlayerOptions
extends VBoxContainer
## One player's options (colour, view, assist); join tiles and pause menu.

enum Kind { COLOR, VIEW, ASSIST }

const DOT := 30

var row := 0
var settings: PlayerSettings
## no focus frame, values faded
var locked := false

var _kinds: Array[int] = []
var _keyboard := false
var _roster: JoinRoster
var _index := -1


## roster/index only for the colour row (colours unique per roster)
func setup(player_settings: PlayerSettings, keyboard: bool, roster: JoinRoster = null, index := -1, _px := 24) -> void:
	settings = player_settings
	_keyboard = keyboard
	_roster = roster
	_index = index
	add_theme_constant_override("separation", 12)
	if roster != null:
		_kinds.append(Kind.COLOR)
	_kinds.append_array([Kind.VIEW, Kind.ASSIST])
	refresh()


func row_kind() -> int:
	return _kinds[row]


## true if moved
func move(d: int) -> bool:
	var old := row
	row = clampi(row + d, 0, _kinds.size() - 1)
	if row != old:
		refresh()
	return row != old


## true if changed
func change(d: int) -> bool:
	match _kinds[row]:
		Kind.COLOR:
			var old := settings.color
			_roster.cycle_color(_index, d)
			if settings.color == old:
				return false
		Kind.VIEW:
			settings.view = posmod(settings.view + d, 2) as PlayerSettings.View
		Kind.ASSIST:
			settings.assist = not settings.assist
	refresh()
	return true


func refresh() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var mine := CarModel.PALETTE[settings.color]
	for i in _kinds.size():
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", _focus_box(i == row and not locked, mine))
		if locked:
			box.modulate.a = 0.55
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		box.add_child(v)
		var k := _kinds[i]
		var key := MenuKit.text(_key_text(k), 18)
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		key.modulate.a = 0.75
		v.add_child(key)
		match k:
			Kind.COLOR:
				v.add_child(_dots())
			Kind.VIEW:
				v.add_child(_toggle(PlayerSettings.VIEW_NAMES, settings.view))
			Kind.ASSIST:
				v.add_child(_toggle(["Aus", "An"], 1 if settings.assist else 0))
		add_child(box)


func _key_text(k: int) -> String:
	match k:
		Kind.COLOR:
			return "FARBE · " + Race.COLOR_NAMES[settings.color]
		Kind.VIEW:
			return "ANSICHT"
		_:
			return "FAHRHILFE"


static func _focus_box(on: bool, color: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.set_corner_radius_all(16)
	b.content_margin_left = 12
	b.content_margin_right = 12
	b.content_margin_top = 8
	b.content_margin_bottom = 10
	if on:
		b.bg_color = Color.WHITE.lerp(color, 0.16)
		b.set_border_width_all(4)
		b.border_color = color
	else:
		b.bg_color = Color(0, 0, 0, 0)
	return b


## own colour ringed, taken ones faded
func _dots() -> Control:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	var taken: Array[int] = _roster.taken_colors(_index) if _roster else []
	for c in CarModel.PALETTE.size():
		var dot := Panel.new()
		var b := StyleBoxFlat.new()
		b.bg_color = CarModel.PALETTE[c]
		b.set_corner_radius_all(DOT)
		b.set_border_width_all(3)
		b.border_color = MenuKit.INK
		if c == settings.color:
			b.expand_margin_left = 4
			b.expand_margin_right = 4
			b.expand_margin_top = 4
			b.expand_margin_bottom = 4
			b.set_border_width_all(5)
		dot.add_theme_stylebox_override("panel", b)
		dot.custom_minimum_size = Vector2(DOT, DOT)
		if c in taken:
			dot.modulate.a = 0.25
		flow.add_child(dot)
	return flow


## chosen one yellow
static func _toggle(names: Array, on: int) -> HBoxContainer:
	var row_h := HBoxContainer.new()
	row_h.add_theme_constant_override("separation", 8)
	for i in names.size():
		var p := MenuKit.panel(MenuKit.YELLOW if i == on else Color.WHITE, 30, Vector2(10, 4), 3, 3 if i == on else 0)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if i != on:
			p.modulate.a = 0.65
		p.add_child(MenuKit.text(names[i], 20))
		row_h.add_child(p)
	return row_h
