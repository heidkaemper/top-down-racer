class_name ItemModels
extends RefCounted
## flat top-down power-up icons, ~1.6 units wide

const VOXEL := 0.1
const COLORS := [Color("#ff8a1f"), Color("#5b3d8f"), Color("#e8322c"),
	Color("#ff4d6d"), Color("#5fd3ff"), Color("#7fd6a3"), Color("#5fd3ff"), Color("#ffd23f"),
	Color("#ff4da6"), Color("#3a3f4a"), Color("#e8322c")]
const LABELS := ["Turbo", "Öl", "Boxhandschuh", "Rakete", "Schild", "Schlüssel", "Munition", "Glücksbox", "Farbklecks",
	"Rauchbombe", "Dreifach-Rakete"]
## "?" 5 x 7 voxels, top row first
const QUESTION := ["01110", "10001", "00001", "00110", "00100", "00000", "00100"]
const BOX_VOXEL := 0.055
const Q_PIXEL := 0.11  ## voxel size of the "?"
const BOX_TOP := Color("#ff8a1f")
const BOX_COLORS := [Color("#ff4d6d"), Color("#ff8a1f"), Color("#ffd23f"), Color("#4fd36b"), Color("#3f8cff"), Color("#9b5bff")]


static func color(item: int) -> Color:
	return COLORS[item]


static func label(item: int) -> String:
	return LABELS[item]


static func build(item: int) -> Node3D:
	return ModelCache.get_or_build("item:%d" % item, func() -> Node3D: return _build(item))


static func _build(item: int) -> Node3D:
	var root := Node3D.new()
	var g := VoxelGrid.new(VOXEL)
	var mi := MeshInstance3D.new()
	if item == PickupField.Item.SHIELD:
		g.fill_shape(Vector3(-0.7, 0, -0.7), Vector3(0.7, 1.4, 0.7), func(p: Vector3) -> Variant:
			var d := (p - Vector3(0, 0.7, 0)).length()
			if d < 0.65 and d > 0.48:
				return Color("#bff0ff") if p.y > 0.95 and p.x < -0.1 else Color("#5fd3ff")
			return null)
		mi.mesh = VoxelMesher.build(g, AABB(), false)
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(1, 1, 1, 0.65)
		m.roughness = 0.2
		mi.material_override = m
		mi.position.y = -0.7
	elif item == PickupField.Item.BOX:
		g = VoxelGrid.new(BOX_VOXEL)  # finer: keeps "?" readable
		g.fill_shape(Vector3(-0.55, 0, -0.55), Vector3(0.55, 1.1, 0.55), _box_voxel)
		mi.mesh = VoxelMesher.build(g, AABB(), false)
		mi.material_override = VoxelMaterial.get_shared(BOX_VOXEL, false)
		mi.position.y = -0.3
	elif item == PickupField.Item.AMMO:
		g.fill_shape(Vector3(-0.6, 0, -0.6), Vector3(0.6, 0.9, 0.6), _ammo_voxel)
		mi.mesh = VoxelMesher.build(g, AABB(), false)
		mi.material_override = VoxelMaterial.get_shared(VOXEL, false)
		mi.position.y = -0.3
	else:
		var shape := _shape(item)
		g.fill_shape(Vector3(-0.9, 0, -1.0), Vector3(0.9, 0.55, 1.0), func(p: Vector3) -> Variant:
			return shape.call(p.x, p.z, p.y))
		mi.mesh = VoxelMesher.build(g, AABB(), false)
		mi.material_override = VoxelMaterial.get_shared(VOXEL, false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(mi)
	return root


## orange top, rainbow sides, white edges, "?" per face
static func _box_voxel(p: Vector3) -> Variant:
	var e := 0.5  # face voxels at about ±0.5225
	var edges := int(absf(p.x) > e) + int(absf(p.z) > e) + int(p.y > 1.07 or p.y < 0.03)
	if edges >= 2:
		return Color.WHITE
	var top := p.y > 1.07
	# u: right seen from outside, v: down
	var u := p.x
	if not top:
		if p.z < -e:
			u = -p.x
		elif p.x > e:
			u = -p.z
		elif p.x < -e:
			u = p.z
	var v := p.z if top else 0.55 - p.y
	var q := _question(u, v)
	if q == 1:
		return Color.WHITE
	if q == 2:
		return Color("#2a1f4a")  # readable on every colour
	if top:
		return BOX_TOP
	return BOX_COLORS[clampi(int(floor((1.1 - p.y) / 1.1 * BOX_COLORS.size())), 0, BOX_COLORS.size() - 1)]


## 1 = "?", 2 = shadow, 0 = neither; v grows down
static func _question(u: float, v: float) -> int:
	var col := int(floor(u / Q_PIXEL + 2.5))
	var row := int(floor(v / Q_PIXEL + 3.5))
	if _q_bit(col, row):
		return 1
	# half a pixel lower right
	var cs := int(floor((u - Q_PIXEL * 0.5) / Q_PIXEL + 2.5))
	var rs := int(floor((v - Q_PIXEL * 0.5) / Q_PIXEL + 3.5))
	return 2 if _q_bit(cs, rs) else 0


static func _q_bit(col: int, row: int) -> bool:
	if col < 0 or col > 4 or row < 0 or row > 6:
		return false
	return QUESTION[row][col] == "1"


## olive crate, three balls (HUD ammo blue)
static func _ammo_voxel(p: Vector3) -> Variant:
	if absf(p.x) <= 0.5 and absf(p.z) <= 0.35 and p.y < 0.45:
		var rim := absf(p.x) > 0.4 or absf(p.z) > 0.25 or p.y > 0.35 or p.y < 0.1
		return Color("#4b5a32") if rim else Color("#66784a")
	for bx in [-0.33, 0.0, 0.33]:
		if (p - Vector3(bx, 0.56, 0.0)).length() < 0.13:
			return Color("#5fd3ff")
	return null


static func _shape(item: int) -> Callable:
	match item:
		PickupField.Item.TURBO:
			return func(x: float, z: float, y: float) -> Variant:
				if y > 0.3 or absf(x) > 0.7:
					return null
				for c in [-0.75, -0.05]:
					var v: float = z + absf(x) * 0.9 - c
					if v > 0.0 and v < 0.38:
						return Color("#ffd23f") if c < 0.0 and v < 0.2 else Color("#ff8a1f")
				return null
		PickupField.Item.OIL:
			return func(x: float, z: float, y: float) -> Variant:
				if y > 0.3:
					return null
				var round_part := Vector2(x, z - 0.2).length() < 0.5
				var tip := z < 0.2 and z > -0.75 and absf(x) < (z + 0.75) * 0.62
				if round_part or tip:
					return Color("#8f7bff") if Vector2(x + 0.18, z - 0.05).length() < 0.11 else Color("#1b1326")
				return null
		PickupField.Item.GLOVE:
			return func(x: float, z: float, y: float) -> Variant:
				if y > 0.4:
					return null
				if absf(x) < 0.32 and z > 0.4 and z < 0.75:
					return Color.WHITE
				if Vector2(x, z + 0.15).length() < 0.52 or Vector2(x - 0.45, z - 0.05).length() < 0.2:
					return Color("#ff6b5e") if Vector2(x + 0.15, z + 0.35).length() < 0.15 and y > 0.25 else Color("#e8322c")
				return null
		PickupField.Item.ROCKET:
			return func(x: float, z: float, y: float) -> Variant:
				if y > 0.35:
					return null
				if z < -0.6 and z > -0.95 and absf(x) < (z + 0.95) * 0.6:
					return Color("#e8322c")
				if absf(x) < 0.22 and z >= -0.6 and z < 0.65:
					return Color.WHITE if int(floor((z + 0.6) / 0.25)) % 2 == 1 else Color("#e8322c")
				if z > 0.3 and z < 0.7 and absf(x) < 0.48 and absf(x) > 0.18:
					return Color("#ffd23f")
				if z >= 0.65 and z < 0.85 and absf(x) < 0.15:
					return Color("#ff8a1f")
				return null
		PickupField.Item.SPLAT:  # balloon with a knot
			return func(x: float, z: float, y: float) -> Variant:
				var d := Vector2(x, z + 0.05).length() / 0.62
				if d < 1.0 and y < 0.55 * sqrt(1.0 - d * d):
					return Color("#ffc2e0") if Vector2(x + 0.22, z + 0.27).length() < 0.14 and y > 0.3 else Color("#ff4da6")
				if absf(x) < 0.12 and z > 0.55 and z < 0.8 and y < 0.2:
					return Color("#c2307a")
				return null
		PickupField.Item.SMOKE:  # bomb with a lit fuse
			return func(x: float, z: float, y: float) -> Variant:
				var d := Vector2(x, z - 0.18).length() / 0.6
				if d < 1.0 and y < 0.55 * sqrt(1.0 - d * d):
					return Color("#8d93a6") if Vector2(x + 0.2, z + 0.05).length() < 0.14 and y > 0.3 else Color("#3a3f4a")
				if y > 0.2:
					return null
				if x > 0.08 and x < 0.24 and z > -0.66 and z < -0.36:
					return Color("#8a5a2b")
				var spark := Vector2(x - 0.18, z + 0.8).length()
				if spark < 0.17:
					return Color("#ffd23f") if spark < 0.09 else Color("#ff8a1f")
				return null
		PickupField.Item.TRIPLE:  # drawn at 65 %: wide
			return func(x0: float, z0: float, y: float) -> Variant:
				var x := x0 / 0.65
				var z := z0 / 0.65
				if y > 0.3:
					return null
				for k in 3:
					var cx := -0.56 + 0.56 * k
					var zz := z + (0.15 if k == 1 else 0.0)
					var ax := absf(x - cx)
					if zz < -0.5 and zz > -0.8 and ax < (zz + 0.8) * 0.45:
						return Color("#e8322c")
					if ax < 0.13 and zz >= -0.5 and zz < 0.55:
						return Color.WHITE if int(floor((zz + 0.5) / 0.22)) % 2 == 1 else Color("#e8322c")
					if zz > 0.3 and zz < 0.62 and ax < 0.26 and ax >= 0.13:
						return Color("#ffd23f")
				return null
		_:  # WRENCH
			return func(x: float, z: float, y: float) -> Variant:
				if y > 0.3:
					return null
				if absf(x) < 0.14 and z > -0.3 and z < 0.75:
					return Color("#b8c0cc")
				var ring := Vector2(x, z + 0.5).length()
				if ring < 0.38 and not (absf(x) < 0.13 and z < -0.45):
					return Color("#8d96a3")
				return null
