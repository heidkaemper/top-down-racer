class_name SmokeFog
extends Control
## smoke-bomb veil over a player's view; frees itself

const HOLD := 1.5
const FADE := 0.6
const IN := 0.15
const PUFFS := 14
const GREY := Color(0.74, 0.75, 0.79)

var _puffs: Array[Vector4] = []  # x, y (view share), radius (diagonal share), drift
var _age := 0.0


static func make(view: Vector2, rng: RandomNumberGenerator) -> SmokeFog:
	var f := SmokeFog.new()
	f.size = view
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in PUFFS:
		f._puffs.append(Vector4(rng.randf(), rng.randf_range(0.1, 0.95), rng.randf_range(0.12, 0.22), rng.randf_range(-0.04, 0.04)))
	return f


func alpha() -> float:
	if _age < IN:
		return _age / IN
	return clampf(1.0 - (_age - IN - HOLD) / FADE, 0.0, 1.0)


func _process(dt: float) -> void:
	_age += dt
	if _age >= IN + HOLD + FADE:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var a := alpha()
	draw_rect(Rect2(Vector2.ZERO, size), Color(GREY, 0.42 * a))
	var diag := size.length()
	for p in _puffs:
		var c := Vector2((p.x + p.w * _age) * size.x, (p.y - 0.02 * _age) * size.y)
		var r := p.z * diag
		for layer in 3:  # soft edge
			draw_circle(c, r * (1.0 - 0.25 * layer), Color(GREY.lightened(0.08 * layer), 0.22 * a))
