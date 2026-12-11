class_name CarModel
extends RefCounted
## Voxel race car. Origin centre on ground, front is -Z.

const VOXEL_SIZE := 0.1
const LENGTH := 2.5
const WIDTH := 1.35
const PALETTE: Array[Color] = [
	Color("#e8322c"), Color("#2f7bff"), Color("#ffcc1a"), Color("#22c55e"),
	Color("#9b5cff"), Color("#ff7ab8"), Color("#ff8a1f"), Color("#1ec8d8"),
	Color("#a8e02a"), Color("#9a5b2e"), Color("#27357a"), Color("#8d93a6"),
]

const GLASS := Color("#1d2b45")
const TIRE := Color("#1b1b22")
const HUB := Color("#c9ced8")
const HEADLIGHT := Color("#fff6b0")
const TAILLIGHT := Color("#ff3040")
const STRUT := Color("#333333")


## by colour pair; wrecks reuse the grid to shatter
static var _grids := {}


static func build_grid(main: Color, accent: Color) -> VoxelGrid:
	var key := main.to_html() + accent.to_html()
	if not _grids.has(key):
		_grids[key] = _build_grid(main, accent)
	return _grids[key]


static func _build_grid(main: Color, accent: Color) -> VoxelGrid:
	var g := VoxelGrid.new(VOXEL_SIZE)
	var dark := Color(main.r * 0.7, main.g * 0.7, main.b * 0.7)
	g.fill_shape(Vector3(-WIDTH / 2, 0, -LENGTH / 2), Vector3(WIDTH / 2, 1.15, LENGTH / 2),
		func(p: Vector3) -> Variant:
			# mockup: x forward, y up, z lateral
			return _sample(-p.z, p.y, p.x, main, accent, dark))
	return g


static func build_mesh_instance(main: Color, accent: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = VoxelMesher.build(build_grid(main, accent))
	mi.material_override = VoxelMaterial.get_shared(VOXEL_SIZE, false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.position = Vector3.ZERO
	return mi


static func _sample(x: float, y: float, z: float, m: Color, a: Color, dark: Color) -> Variant:
	var l := LENGTH
	var w := WIDTH
	var az := absf(z)
	for wx in [-0.78, 0.8]:
		var d := Vector2(x - wx, y - 0.3).length()
		if d < 0.31 and az > w / 2 - 0.27:
			return HUB if (d < 0.13 and az > w / 2 - 0.08) else TIRE
	if az > w / 2 - 0.22:
		if y > 0.3 and y < 0.6 and absf(x) < l / 2 - 0.15:
			return m
		return null
	if y > 0.2 and y < 0.62 and absf(x) < l / 2:
		if x > l / 2 - 0.16 and y > 0.36 and y < 0.52 and az > 0.25:
			return HEADLIGHT
		if x < -l / 2 + 0.14 and y > 0.4 and az > 0.28:
			return TAILLIGHT
		if az < 0.15 and y > 0.5:
			return a
		return dark if y < 0.3 else m
	if y >= 0.62 and y < 0.98 and x > -0.68 and x < 0.42 - (y - 0.62) * 0.6 and az < w / 2 - 0.3 + (0.98 - y) * 0.15:
		if y > 0.88:
			return a if az < 0.15 else m
		return GLASS
	if x < -l / 2 + 0.25 and x > -l / 2 and y > 0.86 and y < 1.0 and az < w / 2 - 0.05:
		return a
	if x < -l / 2 + 0.2 and x > -l / 2 + 0.05 and y >= 0.62 and y <= 0.86 and absf(az - 0.4) < 0.08:
		return STRUT
	return null
