class_name PlayerHud
extends Control
## sticker HUD for one view; u = 1 % of view width

const OUTLINE := Color("#2a1e3a")
## seconds
const SLIDE := 0.32

## car colour (place badge)
var color := Color.WHITE

var _center: Label
var _grace: Label
var _notice: Label
var _notice_tween: Tween
var _item_sticker: HudWidgets.Sticker
var _slot_item := -2
var _preview: SubViewportContainer  ## one preview; model swapped
var _pivot: Node3D
var _models := {}  ## item -> model, kept for roulette
var _bucket: HudWidgets.PaintBucket
var _ammo_label: Label
var _charges_label: Label  ## "×3" triple rocket
var _lap_sticker: HudWidgets.Sticker
var _flag: HudWidgets.Flag
var _lap_label: Label
var _badge: HudWidgets.Badge
var _window: Control
var _num: Label
var _old_num: Label
var _platz: Label
var _font: SystemFont
var _place := -1
var _slide_t := -1.0
var _slide_dir := 0
var _u := 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Arial Black", "Helvetica Neue", "Arial"])
	_font.font_weight = 900
	_center = _label(HORIZONTAL_ALIGNMENT_CENTER)
	_center.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_center.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_grace = _label(HORIZONTAL_ALIGNMENT_CENTER)
	_notice = _label(HORIZONTAL_ALIGNMENT_CENTER)
	_notice.modulate.a = 0.0
	_item_sticker = HudWidgets.Sticker.new()
	add_child(_item_sticker)
	_charges_label = _label(HORIZONTAL_ALIGNMENT_RIGHT, _item_sticker)
	_charges_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_bucket = HudWidgets.PaintBucket.new()
	add_child(_bucket)
	_ammo_label = _label(HORIZONTAL_ALIGNMENT_CENTER, _bucket)
	_ammo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lap_sticker = HudWidgets.Sticker.new()
	add_child(_lap_sticker)
	_flag = HudWidgets.Flag.new()
	_lap_sticker.add_child(_flag)
	_lap_label = _label(HORIZONTAL_ALIGNMENT_LEFT, _lap_sticker)
	_lap_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lap_label.add_theme_color_override("font_color", OUTLINE)
	_lap_label.add_theme_constant_override("outline_size", 0)
	_badge = HudWidgets.Badge.new()
	add_child(_badge)
	_window = Control.new()
	_window.clip_contents = true
	_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.add_child(_window)
	_old_num = _label(HORIZONTAL_ALIGNMENT_CENTER, _window)
	_num = _label(HORIZONTAL_ALIGNMENT_CENTER, _window)
	for l in [_num, _old_num]:
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_old_num.visible = false
	_platz = _label(HORIZONTAL_ALIGNMENT_CENTER, _badge)
	_platz.text = "PLATZ"


func _label(align: HorizontalAlignment, parent: Node = null) -> Label:
	var l := Label.new()
	l.horizontal_alignment = align
	l.add_theme_font_override("font", _font)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", OUTLINE)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent else self).add_child(l)
	return l


## countdown/grace/roll: seconds (countdown <= 0: "LOS!"); cannon 0..1
func show_state(pos: int, total: int, lap: int, laps: int, wrong_way: bool,
		finished: bool, countdown: float, grace := 0.0, item := -1, cannon := 1.0, roll := -1.0, charges := 0) -> void:
	var h := maxf(size.y, 100.0)
	var u := maxf(size.x, 100.0) / 100.0
	# by width too: 2-player split is narrow
	_style(_center, minf(h * 0.13, size.x * 0.075))
	_style(_grace, h * 0.06)
	_grace.position = Vector2(0, h * 0.04)
	_grace.size = Vector2(size.x, h * 0.1)
	_grace.add_theme_color_override("font_color", Color("#ffd23f"))
	_style(_notice, h * 0.05)
	_notice.position = Vector2(0, h * 0.17)
	_notice.size = Vector2(size.x, h * 0.08)
	_grace.text = "Noch %d s!" % ceili(grace) if grace > 0.0 and not finished else ""
	_center.position = Vector2(0, h * 0.3)
	_center.size = Vector2(size.x, h * 0.3)
	_set_place(pos)
	_lap_label.text = "%d/%d" % [mini(lap, laps), laps]
	_ammo_label.text = str(roundi(clampf(cannon, 0.0, 1.0) * PaintCannon.MAGAZINE))
	_bucket.fill = clampf(cannon, 0.0, 1.0)
	_layout(u)
	_show_slot(LuckyBox.roulette_item(roll, item) if roll >= 0.0 and item >= 0 else item, roll >= 0.0)
	_charges_label.text = "×%d" % charges if item == PickupField.Item.TRIPLE and roll < 0.0 and charges > 0 else ""
	if countdown > 0.0:
		_center.text = str(ceili(countdown))
	elif countdown > -0.8:
		_center.text = "LOS!"
	elif finished:
		_center.text = "IM ZIEL\nPlatz %d" % pos
	elif wrong_way:
		_center.text = "FALSCHE RICHTUNG!"
	else:
		_center.text = ""


func lap_text() -> String:
	return _lap_label.text


func place_text() -> String:
	return _num.text


func charges_text() -> String:
	return _charges_label.text


func ammo_count() -> int:
	return int(_ammo_label.text)


func is_sliding() -> bool:
	return _slide_t >= 0.0


## -1 up (overtaking), +1 down (overtaken)
func slide_dir() -> int:
	return _slide_dir


## for layout checks
func sticker_rects() -> Array[Rect2]:
	return [_item_sticker.get_rect(), _bucket.get_rect(), _lap_sticker.get_rect(), _badge.get_rect()]


func _set_place(pos: int) -> void:
	if pos == _place:
		return
	if _place > 0:
		_old_num.text = str(_place)
		_slide_dir = -1 if pos < _place else 1
		_slide_t = 0.0
	_place = pos
	_num.text = str(pos)


func advance(dt: float) -> void:
	if _slide_t >= 0.0:
		_slide_t += dt
		if _slide_t >= SLIDE:
			_slide_t = -1.0
	_place_numbers()


func _process(dt: float) -> void:
	advance(dt)


func _layout(u: float) -> void:
	var redraw := not is_equal_approx(u, _u)
	_u = u
	# item, top left
	_item_sticker.u = u
	_item_sticker.position = Vector2(2.4, 2.4) * u
	_item_sticker.size = Vector2(10.5, 10.5) * u
	_turn(_item_sticker, -4.0)
	_style(_charges_label, 3.0 * u)
	_charges_label.position = Vector2(0, 0)
	_charges_label.size = _item_sticker.size - Vector2(0.6, 0.2) * u
	# bucket
	_bucket.u = u
	_bucket.position = Vector2(14.4, 3.6) * u
	_bucket.size = Vector2(5.6, 7.4) * u
	_turn(_bucket, 5.0)
	_style(_ammo_label, 2.6 * u)
	_ammo_label.position = Vector2.ZERO
	_ammo_label.size = _bucket.size
	_bucket.queue_redraw()
	# lap, top right
	var px := 3.1 * u
	_style(_lap_label, px)
	_lap_label.add_theme_constant_override("outline_size", 0)
	var text_w := _font.get_string_size(_lap_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px)).x
	var pad := Vector2(1.6, 0.6) * u
	var flag := Vector2(3.6, 2.6) * u
	var lap_h := px * 1.25 + pad.y * 2.0
	var lap_w := pad.x * 2.0 + flag.x + 1.0 * u + text_w
	_lap_sticker.u = u
	_lap_sticker.size = Vector2(lap_w, lap_h)
	_lap_sticker.position = Vector2(size.x - 2.8 * u - lap_w, 2.6 * u)
	_turn(_lap_sticker, 2.0)
	_flag.position = Vector2(pad.x, (lap_h - flag.y) * 0.5)
	_flag.size = flag
	_lap_label.position = Vector2(pad.x + flag.x + 1.0 * u, 0)
	_lap_label.size = Vector2(text_w + u, lap_h)
	# place badge, bottom right
	var d := 11.0 * u
	_badge.u = u
	_badge.color = color
	_badge.size = Vector2(d, d)
	_badge.position = Vector2(size.x - 2.6 * u - d, size.y - 2.6 * u - d)
	_turn(_badge, -4.0)
	_window.position = Vector2(0, 0.6 * u)
	_window.size = Vector2(d, 6.6 * u)
	for l in [_num, _old_num]:
		_style(l, 6.0 * u)
		l.size = _window.size
	_style(_platz, 1.55 * u)
	_platz.size = Vector2(d, 2.0 * u)
	_platz.position = Vector2(0, d - 1.7 * u - 2.0 * u)
	_place_numbers()
	if redraw:
		for w: CanvasItem in [_item_sticker, _lap_sticker, _flag, _badge]:
			w.queue_redraw()
	_badge.queue_redraw()


static func _turn(c: Control, deg: float) -> void:
	c.pivot_offset = c.size * 0.5
	c.rotation_degrees = deg


## still, or old out / new in
func _place_numbers() -> void:
	var hgt := _window.size.y
	if _slide_t < 0.0:
		_num.position = Vector2.ZERO
		_num.modulate.a = 1.0
		_old_num.visible = false
		return
	var k := clampf(_slide_t / SLIDE, 0.0, 1.0)
	k = 1.0 - (1.0 - k) * (1.0 - k)  # ease out
	var d := float(_slide_dir)
	_old_num.visible = true
	_old_num.position = Vector2(0, d * 0.7 * hgt * k)
	_old_num.modulate.a = 1.0 - k
	_num.position = Vector2(0, -d * 0.7 * hgt * (1.0 - k))
	_num.modulate.a = k


## quiet message under the top line; fades in and out
func notice(text: String) -> void:
	_notice.text = text
	if _notice_tween:
		_notice_tween.kill()
	_notice.modulate.a = 0.0
	_notice_tween = create_tween()
	_notice_tween.tween_property(_notice, "modulate:a", 0.9, 0.15)
	_notice_tween.tween_interval(1.6)
	_notice_tween.tween_property(_notice, "modulate:a", 0.0, 0.5)


func notice_text() -> String:
	return _notice.text if _notice.modulate.a > 0.0 or (_notice_tween and _notice_tween.is_running()) else ""


## replaces any current one
func smoke(rng: RandomNumberGenerator) -> void:
	for c in get_children():
		if c is SmokeFog:
			c.queue_free()
	var f := SmokeFog.make(size, rng)
	add_child(f)
	move_child(f, 0)


## replaces any current one; never stacks
func splat(paint: Color, rng: RandomNumberGenerator, strength := 0.5) -> void:
	for c in get_children():
		if c is PaintSplat:
			c.queue_free()
	var p := PaintSplat.make(paint, size, rng, strength)
	add_child(p)
	move_child(p, 0)


func _style(l: Label, px: float) -> void:
	l.add_theme_font_size_override("font_size", int(px))
	l.add_theme_constant_override("outline_size", maxi(4, int(px * 0.18)))



func _show_slot(item: int, rolling: bool) -> void:
	var slot_px := _item_sticker.size.x
	if item != _slot_item:
		if rolling and _slot_item >= 0:
			var audio := get_node_or_null("/root/Audio")
			if audio:
				audio.play_ui("ui_move", -12.0, 1.4)
		_slot_item = item
		_show_item(item, slot_px)
	if _preview:
		var p := Vector2(slot_px, slot_px) * 0.8
		_preview.custom_minimum_size = p
		_preview.size = p
		_preview.position = (Vector2(slot_px, slot_px) - p) * 0.5


func _show_item(item: int, slot_px: float) -> void:
	if item < 0:
		if _preview:
			_preview.visible = false
		return
	if _preview == null:
		_preview = UiStyle.item_preview(item, Vector2i(int(slot_px * 0.8), int(slot_px * 0.8)))
		_item_sticker.add_child(_preview)
		_pivot = _preview.find_child("Pivot", true, false)
		_models[item] = _pivot.get_child(0)
	_preview.visible = true
	for c in _pivot.get_children():
		_pivot.remove_child(c)
	if not _models.has(item):
		_models[item] = ItemModels.build(item)
	_pivot.add_child(_models[item])


func _exit_tree() -> void:
	for m: Node in _models.values():
		if m.get_parent() == null:
			m.free()
	_models.clear()
