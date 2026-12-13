class_name ObstacleModels
extends RefCounted
## obstacle voxel models; ground y = 0, front -Z; tumbleweed mesh in "Spin"

const VOXEL := 0.1
const FINE := 0.06

const SOW := Color("#3d3530")
## light back stripe: visible on dirt roads
const SOW_BACK := Color("#c9a77a")
const SOW_DARK := Color("#2e2019")
const PIGLET := Color("#a8774a")
const PIGLET_STRIPE := Color("#e0b98a")
const SNOUT := Color("#c98f86")
const HOOF := Color("#1c1410")
const TWIG := Color("#c8a46a")
const TWIG_DARK := Color("#9a7a48")
const CONE_ORANGE := Color("#ff6a1a")
const CONE_WHITE := Color("#f4f4f0")
const CONE_BASE := Color("#2a2a2a")
const TUMBLE_RADIUS := 0.7
const BOAR_SCALE := 1.4
const CONE_SCALE := 1.5
const SIGN_SCALE := 1.5


static func boar(piglet: bool) -> Node3D:
	return ModelCache.get_or_build("boar:%s" % piglet, func() -> Node3D: return _build_boar(piglet))


static func _build_boar(piglet: bool) -> Node3D:
	var k := (0.6 if piglet else 1.0) * BOAR_SCALE
	var body_col := PIGLET if piglet else SOW
	var g := VoxelGrid.new(FINE if piglet else VOXEL)
	g.fill_shape(Vector3(-0.5, 0, -1.1) * k, Vector3(0.5, 1.0, 0.9) * k, func(p: Vector3) -> Variant:
		var q := p / k
		# body
		var b := Vector3(q.x / 0.38, (q.y - 0.5) / 0.32, (q.z - 0.1) / 0.62)
		if b.length() < 1.0:
			if piglet and q.y > 0.5 and absi(int(floor(q.x / 0.12))) % 2 == 1:
				return PIGLET_STRIPE
			if q.y > 0.7 and absf(q.x) < 0.1:
				return SOW_BACK if not piglet else PIGLET_STRIPE
			return body_col
		# head and snout
		if (q - Vector3(0, 0.52, -0.6)).length() < 0.27:
			if q.y > 0.6 and absf(q.x) > 0.1 and absf(q.x) < 0.2 and q.z < -0.7:
				return Color.BLACK  # eyes
			return body_col
		if absf(q.x) < 0.12 and q.y > 0.36 and q.y < 0.56 and q.z < -0.75 and q.z > -0.98:
			return SNOUT
		# ears
		if absf(absf(q.x) - 0.17) < 0.06 and q.y > 0.7 and q.y < 0.86 and q.z > -0.62 and q.z < -0.5:
			return SOW_DARK if not piglet else body_col.darkened(0.2)
		# legs
		if q.y < 0.3 and absf(absf(q.x) - 0.2) < 0.08 and (absf(q.z + 0.3) < 0.08 or absf(q.z - 0.45) < 0.08):
			return HOOF if q.y < 0.08 else body_col.darkened(0.15)
		# tail
		if absf(q.x) < 0.05 and q.y > 0.55 and q.y < 0.7 and q.z > 0.7 and q.z < 0.82:
			return body_col.darkened(0.2)
		return null)
	return _wrap(g, FINE if piglet else VOXEL)


static func tumbleweed() -> Node3D:
	return ModelCache.get_or_build("tumbleweed", func() -> Node3D: return _build_tumbleweed())


static func _build_tumbleweed() -> Node3D:
	var r := TUMBLE_RADIUS
	var g := VoxelGrid.new(VOXEL)
	g.fill_shape(Vector3(-r, -r, -r), Vector3(r, r, r), func(p: Vector3) -> Variant:
		var d := p.length()
		if d > r or d < r * 0.35:
			return null
		# wavy shells thinned by a hash
		var shell := absf(fmod(d * 9.0 + sin(p.x * 7.0) + cos(p.z * 6.0), 2.0) - 1.0)
		if shell > 0.45 and _hash(p) > 0.25:
			return null
		return TWIG_DARK if _hash(p * 1.7) > 0.6 else TWIG)
	var root := Node3D.new()
	var spin := Node3D.new()
	spin.name = "Spin"
	spin.position.y = r
	root.add_child(spin)
	spin.add_child(_mesh(g, VOXEL))
	return root


const ROCK_RADIUS := 0.6
const ROCK := Color("#3a3438")
const ROCK_GLOW := Color("#ff6a10")


static func lava_rock() -> Node3D:
	return ModelCache.get_or_build("lava_rock", func() -> Node3D: return _build_lava_rock())


## lumpy basalt ball with glowing cracks; "Spin" pivot at the centre
static func _build_lava_rock() -> Node3D:
	var r := ROCK_RADIUS
	var g := VoxelGrid.new(VOXEL)
	g.fill_shape(Vector3(-r, -r, -r), Vector3(r, r, r), func(p: Vector3) -> Variant:
		var d := p.length() + (_hash(p * 0.9) - 0.5) * 0.15
		if d > r:
			return null
		return ROCK_GLOW if _hash(p * 2.1) > 0.8 else (ROCK.lightened(0.12) if p.y > r * 0.4 else ROCK))
	var root := Node3D.new()
	var spin := Node3D.new()
	spin.name = "Spin"
	spin.position.y = r
	root.add_child(spin)
	spin.add_child(_mesh(g, VOXEL))
	return root


static func cone() -> Node3D:
	return ModelCache.get_or_build("cone", func() -> Node3D: return _build_cone())


static func _build_cone() -> Node3D:
	var g := VoxelGrid.new(FINE)
	var k := CONE_SCALE
	g.fill_shape(Vector3(-0.32, 0, -0.32) * k, Vector3(0.32, 0.8, 0.32) * k, func(q: Vector3) -> Variant:
		var p := q / k
		if p.y < 0.07:
			return CONE_BASE if maxf(absf(p.x), absf(p.z)) < 0.31 else null
		var rad := lerpf(0.24, 0.05, (p.y - 0.07) / 0.73)
		if Vector2(p.x, p.z).length() > rad:
			return null
		if (p.y > 0.32 and p.y < 0.43) or (p.y > 0.56 and p.y < 0.64):
			return CONE_WHITE
		return CONE_ORANGE)
	return _wrap(g, FINE)


## boar-crossing sign; face looks along +Z
static func deer_sign() -> Node3D:
	return ModelCache.get_or_build("deer_sign", func() -> Node3D: return _build_deer_sign())


static func _build_deer_sign() -> Node3D:
	var g := VoxelGrid.new(FINE)
	var k := SIGN_SCALE
	g.fill_shape(Vector3(-0.5 * k, 0, -0.06), Vector3(0.5 * k, 2.1 * k, 0.06), func(q: Vector3) -> Variant:
		var p := Vector3(q.x / k, q.y / k, q.z)
		if p.y < 1.3:
			return Color("#8a8a8a") if absf(p.x) < 0.05 and absf(p.z) < 0.05 else null
		var h := 2.05 - p.y  # 0 at the tip
		var half := h * 0.58
		if h < 0.0 or h > 0.75 or absf(p.x) > half:
			return null
		var inner := h > 0.14 and h < 0.66 and absf(p.x) < half - 0.1
		if not inner:
			return Color("#d8262a")
		if p.z > 0.0 and absf(p.x) < 0.17 and h > 0.4 and h < 0.55:
			return Color("#222222")  # the boar
		return Color.WHITE)
	return _wrap(g, FINE)


static func bush() -> Node3D:
	return ModelCache.get_or_build("bush", func() -> Node3D: return _build_bush())


static func _build_bush() -> Node3D:
	var g := VoxelGrid.new(VOXEL)
	g.fill_shape(Vector3(-0.8, 0, -0.8), Vector3(0.8, 1.1, 0.8), func(p: Vector3) -> Variant:
		var q := Vector3(p.x, (p.y - 0.45) * 1.3, p.z)
		if q.length() > 0.7 + 0.12 * (_hash(p) - 0.5):
			return null
		return Color("#2f6b2f") if _hash(p * 2.3) > 0.5 else Color("#3c8a3a"))
	return _wrap(g, VOXEL)


static func _wrap(g: VoxelGrid, voxel: float) -> Node3D:
	var root := Node3D.new()
	root.add_child(_mesh(g, voxel))
	return root


static func _mesh(g: VoxelGrid, voxel: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = VoxelMesher.build(g, AABB(), false)
	mi.material_override = VoxelMaterial.get_shared(voxel, false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


static func _hash(p: Vector3) -> float:
	return fposmod(sin(p.dot(Vector3(12.9898, 78.233, 37.719))) * 43758.5453, 1.0)
