class_name MenuKit
extends RefCounted
## Sticker-style menu widgets, laid out for 1920x1080.

const INK := Color("#2a1e3a")
const PEACH := Color("#f4c9a0")
const CREAM := Color("#fff4e6")
const YELLOW := Color("#ffd23f")
const BAR := Color(0.165, 0.118, 0.227, 0.86)
const GREEN := Color("#2fbf55")
const RED := Color("#e8322c")
const GREY := Color("#6b6280")


class Background extends Control:
	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), MenuKit.PEACH)
		var stripe := Color(1, 1, 1, 0.18)
		var w := 58.0
		var slope := tan(deg_to_rad(35.0)) * size.y
		var x := -slope
		while x < size.x + slope:
			draw_colored_polygon(PackedVector2Array([Vector2(x, size.y), Vector2(x + w, size.y),
				Vector2(x + w + slope, 0), Vector2(x + slope, 0)]), stripe)
			x += w * 2.0


static func background() -> Control:
	return Background.new()


static func box(bg: Color, radius := 18, border := 5, shadow := 7, border_color := INK) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.set_corner_radius_all(radius)
	b.set_border_width_all(border)
	b.border_color = border_color
	if shadow > 0:
		b.shadow_color = INK
		b.shadow_size = 1
		b.shadow_offset = Vector2(0, shadow)
	b.anti_aliasing = true
	return b


static func panel(bg := Color.WHITE, radius := 18, pad := Vector2(24, 18), border := 5, shadow := 7) -> PanelContainer:
	var p := PanelContainer.new()
	var b := box(bg, radius, border, shadow)
	b.content_margin_left = pad.x
	b.content_margin_right = pad.x
	b.content_margin_top = pad.y
	b.content_margin_bottom = pad.y
	p.add_theme_stylebox_override("panel", b)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## containers reset child rotation, so tilted pieces need this wrapper
class TiltBox extends Container:
	var deg := 0.0
	var grow := 1.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _get_minimum_size() -> Vector2:
		var m := Vector2.ZERO
		for c in get_children():
			if c is Control:
				m = m.max(c.get_combined_minimum_size())
		return m

	func _notification(what: int) -> void:
		if what == NOTIFICATION_SORT_CHILDREN:
			for c in get_children():
				if c is Control:
					fit_child_in_rect(c, Rect2(Vector2.ZERO, size))
					c.pivot_offset = c.size * 0.5
					c.rotation_degrees = deg
					c.scale = Vector2.ONE * grow


## for use inside a container
static func tilted(c: Control, deg: float, scale_by := 1.0) -> Control:
	var t := TiltBox.new()
	t.deg = deg
	t.grow = scale_by
	t.size_flags_horizontal = c.size_flags_horizontal
	t.size_flags_vertical = c.size_flags_vertical
	t.add_child(c)
	return t


## for freely placed controls, not in a box
static func tilt(c: Control, deg: float, scale_by := 1.0) -> void:
	var apply := func() -> void:
		c.pivot_offset = c.size * 0.5
		c.rotation_degrees = deg
		c.scale = Vector2.ONE * scale_by
	c.resized.connect(apply)
	apply.call()


static func text(t: String, px: int, color := INK, outline := false) -> Label:
	var l := UiStyle.label(t, px, Color.WHITE if outline else color, outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## top left; add to a full-screen control
static func title(t: String) -> Control:
	var p := panel(YELLOW, 16, Vector2(40, 6))
	p.add_child(text(t, 66))
	p.position = Vector2(58, 50)
	tilt(p, -3.0)
	return p


## yellow and tilted when chosen
static func pill(t: String, on: bool, sub := "", px := 32) -> Control:
	var p := panel(YELLOW if on else Color.WHITE, 40, Vector2(34, 12), 5, 7 if on else 5)
	var box_v := VBoxContainer.new()
	box_v.add_theme_constant_override("separation", -4)
	p.add_child(box_v)
	box_v.add_child(text(t, px))
	if sub != "":
		var s := text(sub, int(px * 0.62))
		s.modulate.a = 0.75
		box_v.add_child(s)
	if on:
		return tilted(p, -2.0, 1.06)
	p.modulate.a = 0.82
	return p


static func pills(items: Array, on: int, subs: Array = [], px := 32) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	for i in items.size():
		row.add_child(pill(items[i], i == on, subs[i] if i < subs.size() else "", px))
	return row


## yellow and tinted when focused
static func focus_box(on: bool) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.set_corner_radius_all(26)
	b.content_margin_left = 24
	b.content_margin_right = 24
	b.content_margin_top = 12
	b.content_margin_bottom = 12
	if on:
		b.bg_color = Color(1.0, 0.82, 0.25, 0.22)
		b.set_border_width_all(6)
		b.border_color = YELLOW
	else:
		b.bg_color = Color(0, 0, 0, 0)
	return b


## A green, B red, START grey
static func glyph(t: String) -> Control:
	var wide := t.length() > 2
	var p := PanelContainer.new()
	var col := GREEN if t == "A" else (RED if t == "B" else GREY)
	var b := box(col, 10 if wide else 22, 3, 0, Color.WHITE)
	b.content_margin_left = 10 if wide else 0
	b.content_margin_right = 10 if wide else 0
	p.add_theme_stylebox_override("panel", b)
	p.custom_minimum_size = Vector2(44, 44)
	var l := UiStyle.label(t, 16 if wide else 22, Color.WHITE, false)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


## entries: [glyph, meaning] pairs
static func hint_bar(entries: Array) -> Control:
	var bar := PanelContainer.new()
	var b := StyleBoxFlat.new()
	b.bg_color = BAR
	bar.add_theme_stylebox_override("panel", b)
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -96
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 56)
	bar.add_child(row)
	for e: Array in entries:
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 12)
		var g := glyph(e[0])
		g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		item.add_child(g)
		var l := UiStyle.label(e[1], 26, Color.WHITE, false)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		item.add_child(l)
		row.add_child(item)
	return bar
