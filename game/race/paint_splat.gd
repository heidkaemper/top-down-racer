class_name PaintSplat
extends Control
## paint blobs on a player's view; strength 0..1 scales them

const HOLD_WEAK := 2.0
const HOLD_STRONG := 4.5
const FADE := 1.0
const COLS := 4
const ROWS := 2
const BLOBS_WEAK := 4
const BLOBS_STRONG := 7
const SIZE_WEAK := 0.85
const SIZE_STRONG := 1.05
## seconds; each blob takes SLAP
const SPREAD := 0.3
const SLAP := 0.14
## seconds after its blob landed
const RUN := 1.6

var color := Color.MAGENTA
var hold := 3.25
var _blobs: Array[Dictionary] = []  # {centre, delay, circles: [Vector3 offset x, y, r], drips: [Vector4 dx, dy, length, width]}
var _age := 0.0


static func make(paint: Color, view: Vector2, rng: RandomNumberGenerator, strength := 0.5) -> PaintSplat:
	var s := PaintSplat.new()
	s.color = paint
	s.hold = lerpf(HOLD_WEAK, HOLD_STRONG, strength)
	var blobs := roundi(lerpf(BLOBS_WEAK, BLOBS_STRONG, strength))
	var grow := lerpf(SIZE_WEAK, SIZE_STRONG, strength)
	s.size = view
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	# one blob per 4 x 2 grid cell: keeps gaps
	var cells: Array[int] = []
	for k in COLS * ROWS:
		cells.append(k)
	for k in range(cells.size() - 1, 0, -1):
		var j := rng.randi_range(0, k)
		var tmp := cells[k]
		cells[k] = cells[j]
		cells[j] = tmp
	var cw := view.x / COLS
	var ch := view.y / ROWS
	for n in blobs:
		var c := cells[n]
		var centre := Vector2((c % COLS + rng.randf_range(0.25, 0.75)) * cw, (c / COLS + rng.randf_range(0.3, 0.7)) * ch)
		var r := sqrt(view.x * view.y) * rng.randf_range(0.125, 0.145) * grow
		var circles: Array[Vector3] = [Vector3(0, 0, r)]
		for k in rng.randi_range(6, 9):  # edge lumps and drops
			var a := rng.randf_range(0.0, TAU)
			var far := rng.randf() < 0.3
			var d := r * (rng.randf_range(1.15, 1.6) if far else rng.randf_range(0.7, 1.0))
			var rr := r * (rng.randf_range(0.08, 0.15) if far else rng.randf_range(0.3, 0.45))
			circles.append(Vector3(cos(a) * d, sin(a) * d, rr))
		var drips: Array[Vector4] = []
		for k in rng.randi_range(1, 3):  # drips
			drips.append(Vector4(rng.randf_range(-0.6, 0.6) * r, 0.0, r * rng.randf_range(1.1, 1.7), r * rng.randf_range(0.12, 0.2)))
		var delay := 0.0 if n == 0 else rng.randf_range(0.04, SPREAD)
		s._blobs.append({"centre": centre, "delay": delay, "circles": circles, "drips": drips, "landed": false})
	return s


## 0 -> overshoot -> 1
static func slap_scale(t: float) -> float:
	if t <= 0.0:
		return 0.0
	var k := t / SLAP
	if k < 0.6:
		return lerpf(0.25, 1.15, k / 0.6)
	if k < 1.0:
		return lerpf(1.15, 1.0, (k - 0.6) / 0.4)
	return 1.0


## 0..1 landed
func grown() -> float:
	var sum := 0.0
	for b in _blobs:
		sum += minf(slap_scale(_age - b["delay"]), 1.0)
	return sum / maxf(_blobs.size(), 1.0)


## view share painted when all landed (grid sampled)
func coverage() -> float:
	var hit := 0
	var n := 0
	for gx in 64:
		for gy in 36:
			var p := Vector2((gx + 0.5) / 64.0 * size.x, (gy + 0.5) / 36.0 * size.y)
			n += 1
			if _covered(p):
				hit += 1
	return float(hit) / n


func _covered(p: Vector2) -> bool:
	for b in _blobs:
		for c: Vector3 in b["circles"]:
			if p.distance_to(b["centre"] + Vector2(c.x, c.y)) < c.z:
				return true
	return false


func advance(dt: float) -> void:
	_age += dt
	modulate.a = clampf(1.0 - (_age - hold) / FADE, 0.0, 1.0)
	for b in _blobs:
		if not b["landed"] and _age >= b["delay"]:
			b["landed"] = true
			var audio := get_node_or_null("/root/Audio") if is_inside_tree() else null
			if audio:
				audio.play_ui("paint_hit", -4.0, randf_range(0.55, 0.75))
	# redraw only on change; fade is modulate
	var key := _look_key()
	if key != _drawn_key:
		_drawn_key = key
		queue_redraw()
	if _age >= hold + FADE:
		queue_free()


func _process(dt: float) -> void:
	advance(dt)


## share of view width
const PIXEL := 0.013

var _drawn_key := []


func pixel_size() -> float:
	return maxf(2.0, roundf(size.x * PIXEL))


func _look_key() -> Array:
	var px := pixel_size()
	var key := []
	for b in _blobs:
		var t: float = _age - b["delay"]
		key.append(snappedf(slap_scale(t), 0.01))
		for d: Vector4 in b["drips"]:
			key.append(int(d.z * _run(t) / px))
	return key


static func _run(t: float) -> float:
	var run := clampf((t - SLAP) / RUN, 0.0, 1.0)
	return 1.0 - (1.0 - run) * (1.0 - run)  # ease out


## cached, enclosed gaps filled; plus drips so far
func _cells(b: Dictionary, px: float, run: float) -> Dictionary:
	if not b.has("cells") or b["cells_px"] != px:
		var cells := {}
		var reach := 0.0
		for c: Vector3 in b["circles"]:
			reach = maxf(reach, Vector2(c.x, c.y).length() + c.z)
		var n := int(ceil(reach / px))
		for gx in range(-n, n + 1):
			for gy in range(-n, n + 1):
				var p := (Vector2(gx, gy) + Vector2(0.5, 0.5)) * px
				for c: Vector3 in b["circles"]:
					if p.distance_to(Vector2(c.x, c.y)) < c.z:
						cells[Vector2i(gx, gy)] = true
						break
		_close_gaps(cells)
		b["cells"] = cells
		b["cells_px"] = px
	var out: Dictionary = (b["cells"] as Dictionary).duplicate()
	for d: Vector4 in b["drips"]:
		var w := maxi(1, roundi(d.w / px))
		var x0 := int(floor(d.x / px - w * 0.5 + 0.5))
		var len := int(d.z * run / px)
		for gy in range(0, len + 1):
			for gx in range(x0, x0 + w):
				out[Vector2i(gx, gy)] = true
		if len > 0 and w >= 2:  # rounder drop end
			for gx in range(x0 - 1, x0 + w + 1):
				out[Vector2i(gx, len)] = true
			for gx in range(x0, x0 + w):
				out[Vector2i(gx, len + 1)] = true
	_close_gaps(out)
	return out


## fills single pixels enclosed on four sides
static func _close_gaps(cells: Dictionary) -> void:
	var sides := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var add: Array[Vector2i] = []
	for c: Vector2i in cells:
		for d: Vector2i in sides:
			var e := c + d
			if cells.has(e):
				continue
			var walled := true
			for f: Vector2i in sides:
				walled = walled and cells.has(e + f)
			if walled:
				add.append(e)
	for e in add:
		cells[e] = true


## same-colour pixel runs drawn as one rect
func _draw() -> void:
	var px := pixel_size()
	var shade := color.darkened(0.28)
	var light := color.lightened(0.4)
	var shine_col := color.lightened(0.6)
	for b in _blobs:
		var t: float = _age - b["delay"]
		var k := slap_scale(t)
		if k <= 0.0:
			continue
		var o: Vector2 = ((b["centre"] as Vector2) / px).round() * px  # same raster for all blobs
		var cells := _cells(b, px, _run(t))
		var main: Vector3 = b["circles"][0]
		var hl := Vector2(-main.z * 0.38, -main.z * 0.38)
		var rows := {}
		for c: Vector2i in cells:
			var col := color
			if (Vector2(c) * px + Vector2(px, px) * 0.5).distance_to(hl) < main.z * 0.2:
				col = shine_col
			elif not cells.has(c + Vector2i(0, 1)):
				col = shade
			elif not cells.has(c + Vector2i(0, -1)):
				col = light
			if not rows.has(c.y):
				rows[c.y] = {}
			rows[c.y][c.x] = col
		var cell := px * k
		for y: int in rows:
			var row: Dictionary = rows[y]
			var xs := row.keys()
			xs.sort()
			var i := 0
			while i < xs.size():
				var x0: int = xs[i]
				var col: Color = row[x0]
				var j := i + 1
				while j < xs.size() and xs[j] == xs[j - 1] + 1 and row[xs[j]] == col:
					j += 1
				draw_rect(Rect2(o + Vector2(x0, y) * cell, Vector2(cell * (j - i), cell) + Vector2(0.5, 0.5)), col)
				i = j
