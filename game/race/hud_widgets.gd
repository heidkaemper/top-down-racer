class_name HudWidgets
extends RefCounted
## sticker HUD parts; sizes in u = 1 % of view width

const INK := Color("#2a1e3a")
const PAINT := Color("#5fb8ff")
const PAINT_TOP := Color("#9fd6ff")
const PAINT_EMPTY := Color("#e8e3ee")


static func box(bg: Color, radius: float, border := 0.0, center := true) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.draw_center = center
	b.set_corner_radius_all(int(radius))
	if border > 0.0:
		b.border_color = INK
		b.set_border_width_all(maxi(2, int(border)))
	b.anti_aliasing = true
	return b


## white, dark edge, hard shadow
class Sticker extends Control:
	var u := 1.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_style_box(HudWidgets.box(HudWidgets.INK, 1.6 * u), Rect2(r.position + Vector2(0, 0.8 * u), r.size))
		draw_style_box(HudWidgets.box(Color.WHITE, 1.6 * u, 0.55 * u), r)


class Flag extends Control:
	## waving, COLS x ROWS squares
	const COLS := 6
	const ROWS := 4
	## share of height; pole below
	const CLOTH := 0.7
	## share of height
	const WAVE := 0.07
	const STEPS := 3  # line pieces per square

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var pole := maxf(2.0, size.x * 0.085)
		var knob := pole * 0.85
		var x0 := pole * 1.4
		var top := knob * 1.2
		var fw := size.x - x0 - 1.0
		var fh := size.y * CLOTH - top
		var edge := maxf(1.5, size.y * 0.07)
		draw_rect(Rect2(pole * 0.2, knob, pole, size.y - knob), HudWidgets.INK)
		draw_circle(Vector2(pole * 0.7, knob), knob, HudWidgets.INK)
		# cloth: every edge on the wave
		var cw := fw / COLS
		var ch := fh / ROWS
		for cx in COLS:
			for cy in ROWS:
				var pts := PackedVector2Array()
				for k in STEPS + 1:
					var x := x0 + (cx + float(k) / STEPS) * cw
					pts.append(Vector2(x, top + cy * ch + _wave(x - x0, fw)))
				for k in range(STEPS, -1, -1):
					var x := x0 + (cx + float(k) / STEPS) * cw
					pts.append(Vector2(x, top + (cy + 1) * ch + _wave(x - x0, fw)))
				var c := HudWidgets.INK if (cx + cy) % 2 == 0 else Color.WHITE
				# shade the far side
				var x_mid := (cx + 0.5) * cw
				var shade := clampf(cos(x_mid / fw * TAU * 0.9 + 0.6), 0.0, 1.0) * 0.18
				draw_colored_polygon(pts, c.darkened(shade))
		var line := PackedVector2Array()
		var n := COLS * STEPS
		for k in n + 1:
			var x := float(k) / n * fw
			line.append(Vector2(x0 + x, top + _wave(x, fw)))
		for k in range(n, -1, -1):
			var x := float(k) / n * fw
			line.append(Vector2(x0 + x, top + fh + _wave(x, fw)))
		line.append(line[0])
		draw_polyline(line, HudWidgets.INK, edge, true)

	## 0 at the pole, growing to the free end
	func _wave(x: float, w: float) -> float:
		var t := x / w
		return sin(t * TAU * 0.9) * size.y * WAVE * (0.4 + 0.6 * t)


## fills with ammo left
class PaintBucket extends Control:
	var u := 1.0
	var fill := 1.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var top := 0.6 * u
		var bottom := 1.6 * u
		var edge := maxf(2.0, 0.55 * u)
		var shade := HudWidgets.box(HudWidgets.INK, 0.0)
		_round(shade, top, bottom)
		draw_style_box(shade, Rect2(r.position + Vector2(0, 0.7 * u), r.size))
		var body := HudWidgets.box(Color.WHITE, 0.0)
		_round(body, top, bottom)
		draw_style_box(body, r)
		var inner := r.grow(-edge)
		var h := inner.size.y * clampf(fill, 0.0, 1.0)
		if h > 0.5:
			var paint := HudWidgets.box(HudWidgets.PAINT, 0.0)
			_round(paint, 0.0, maxf(bottom - edge, 0.0))
			var pr := Rect2(inner.position.x, inner.end.y - h, inner.size.x, h)
			draw_style_box(paint, pr)
			draw_rect(Rect2(pr.position, Vector2(pr.size.x, minf(0.4 * u, h))), HudWidgets.PAINT_TOP)
		var line := HudWidgets.box(Color.WHITE, 0.0, 0.55 * u, false)
		_round(line, top, bottom)
		draw_style_box(line, r)

	static func _round(b: StyleBoxFlat, top: float, bottom: float) -> void:
		b.corner_radius_top_left = int(top)
		b.corner_radius_top_right = int(top)
		b.corner_radius_bottom_left = int(bottom)
		b.corner_radius_bottom_right = int(bottom)


## player colour; place number on top
class Badge extends Control:
	var u := 1.0
	var color := Color.WHITE

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var rad := size.x * 0.5
		draw_circle(c + Vector2(0, 0.6 * u), rad + 0.2 * u, HudWidgets.INK)
		draw_circle(c, rad, HudWidgets.INK)
		draw_circle(c, rad - 0.4 * u, Color.WHITE)
		draw_circle(c, rad - 0.9 * u, color)
