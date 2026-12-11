class_name UiStyle
extends RefCounted
## Shared comic font look for menus.

const OUTLINE := Color("#2a1e3a")
const BG := Color("#f4c9a0")
const PANEL := Color("#fff4e6")

static var _font: SystemFont


static func font() -> SystemFont:
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = PackedStringArray(["Arial Black", "Helvetica Neue", "Arial"])
		_font.font_weight = 900
	return _font


static func label(text: String, px: int, color := Color.WHITE, outline := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	if outline:
		l.add_theme_color_override("font_outline_color", OUTLINE)
		l.add_theme_constant_override("outline_size", maxi(4, px / 5))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func panel(color := PANEL) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(24)
	sb.set_border_width_all(6)
	sb.border_color = OUTLINE
	sb.shadow_color = OUTLINE
	sb.shadow_offset = Vector2(0, 8)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 20
	sb.content_margin_bottom = 20
	p.add_theme_stylebox_override("panel", sb)
	return p


## in its own world
static func car_preview(color: Color, px: Vector2i) -> SubViewportContainer:
	return _preview(CarModel.build_mesh_instance(color, Color.WHITE), px, Vector3(0, 3.2, 5.2), Vector3(0, 0.4, 0))


## for the HUD slot
static func item_preview(item: int, px: Vector2i) -> SubViewportContainer:
	return _preview(ItemModels.build(item), px, Vector3(0, 2.6, 1.2), Vector3(0, 0.1, 0))


static func _preview(model: Node3D, px: Vector2i, cam_pos: Vector3, look: Vector3) -> SubViewportContainer:
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(px)
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sv := SubViewport.new()
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.msaa_3d = Viewport.MSAA_4X
	svc.add_child(sv)
	var pivot := Node3D.new()
	pivot.name = "Pivot"
	pivot.add_child(model)
	sv.add_child(pivot)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.position = cam_pos
	sv.add_child(cam)
	cam.look_at_from_position(cam_pos, look, Vector3.UP)
	var light := DirectionalLight3D.new()
	light.light_color = Color("#ffe2c0")
	light.light_energy = 1.6
	sv.add_child(light)
	light.look_at_from_position(Vector3(-3, 5, 4), Vector3.ZERO, Vector3.UP)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#c9d4ff")
	e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment = e
	sv.add_child(env)
	pivot.set_script(load("res://ui/spin.gd"))
	return svc
