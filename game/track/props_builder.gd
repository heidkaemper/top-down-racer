class_name PropsBuilder
extends RefCounted
## Voxel decoration; stays behind the barriers, so no collision.

const MIN_DIST := 12.0
const MAX_DIST := 34.0

static var _noise: FastNoiseLite
static var _ground: FastNoiseLite


static func add_props(grid: VoxelGrid, def: TrackDef, curve: TrackCurve, start_s: float) -> void:
	_noise = FastNoiseLite.new()
	_noise.seed = def.seed
	_noise.frequency = 0.6
	_ground = TerrainBuilder.ground_noise(def)
	var rng := RandomNumberGenerator.new()
	rng.seed = def.seed
	var taken: Array = []  # [Vector2 pos, radius]
	for lane in ShortcutLane.of(def, curve):  # keep shortcut lanes clear
		var steps := int(lane.a.distance_to(lane.b) / 1.5)
		for k in steps + 1:
			var p := lane.a.lerp(lane.b, float(k) / maxi(1, steps))
			taken.append([Vector2(p.x, p.z), lane.half_width + 1.0])
	var off := def.barrier_offset()
	if def.world == "forest":
		_add_forest(grid, def, curve, start_s, rng, taken)
		return
	if def.world == "desert":
		_add_desert(grid, def, curve, start_s, rng, taken)
		return
	if def.world == "volcano":
		_add_volcano(grid, def, curve, start_s, rng, taken)
		return
	if def.world == "track":
		_grandstand(grid, curve, curve.wrap_s(start_s + 30.0), -1.0, off, taken)
		_grandstand(grid, curve, curve.wrap_s(start_s + curve.length * 0.5), 1.0, off, taken)
		for i in 6:
			var p := curve.offset_point(start_s - 6.0 + i * 3.0, off + 1.6)
			_flag(grid, p, [Color("#e8412c"), Color("#3fa7ff"), Color("#ffd23f")][i % 3])
	var area := curve.length * 2.0 * (MAX_DIST - MIN_DIST)
	_scatter(grid, def, curve, rng, taken, int(area / 110.0), 1.6, _round_tree)
	_scatter(grid, def, curve, rng, taken, int(area / 350.0), 1.0, _bush)
	_scatter(grid, def, curve, rng, taken, 14, 0.6, _cone, 10.6, 12.0)


static func _scatter(grid: VoxelGrid, def: TrackDef, curve: TrackCurve, rng: RandomNumberGenerator,
		taken: Array, count: int, radius: float, shape: Callable, dmin := MIN_DIST, dmax := MAX_DIST, lava: LavaMap = null) -> void:
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 30:
		tries += 1
		var s := rng.randf() * curve.length
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var lat := side * rng.randf_range(dmin + radius, dmax - radius)
		var p := curve.offset_point(s, lat)
		if curve.nearest(p, dmax + 2.0)["distance"] < dmin + radius:
			continue
		if lava and _near_lava(lava, p, radius + 0.6):
			continue
		var ok := true
		for t in taken:
			if Vector2(p.x, p.z).distance_to(t[0]) < radius + t[1] + 0.4:
				ok = false
				break
		if not ok:
			continue
		taken.append([Vector2(p.x, p.z), radius])
		# snap so thin trunks always get a column
		var v := grid.voxel_size
		p = Vector3((floor(p.x / v) + 0.5) * v, _ground_height(curve, p, def), (floor(p.z / v) + 0.5) * v)
		shape.call(grid, p, rng.randf())
		placed += 1


static func _ground_height(curve: TrackCurve, p: Vector3, def: TrackDef) -> float:
	var n: Dictionary = curve.nearest(p, 40.0)
	var d: float = n["distance"]
	var g := _ground.get_noise_2d(p.x, p.z) * 0.5 + 0.5
	var h := TerrainBuilder.ground_height(def, d, n["s"] if d != INF else 0.0, g)
	return roundi(h / TerrainBuilder.VOXEL) * TerrainBuilder.VOXEL


# ------------------------------------------------------------------ desert

static func _add_desert(grid: VoxelGrid, def: TrackDef, curve: TrackCurve, start_s: float,
		rng: RandomNumberGenerator, taken: Array) -> void:
	_start_arch(grid, def, curve, start_s, taken, Color("#c9643f"), Color("#ff8a1f"))
	var oasis := TerrainBuilder.pond_spot(def, curve)
	if oasis != Vector3.INF:
		taken.append([Vector2(oasis.x, oasis.z), TerrainBuilder.POND_RADIUS + 1.0])
		var lanes := ShortcutLane.of(def, curve)
		for k in 4:
			var a := k * TAU / 4.0 + 0.4
			var p := oasis + Vector3(cos(a), 0, sin(a)) * (TerrainBuilder.POND_RADIUS + 1.6)
			var in_lane := false
			for lane in lanes:
				in_lane = in_lane or lane.distance(p) < lane.half_width + 2.5
			if in_lane:
				continue
			taken.append([Vector2(p.x, p.z), 1.2])
			_palm(grid, Vector3(p.x, _ground_height(curve, p, def), p.z), rng.randf())
	# mesa in the inner loop
	var mid := TerrainBuilder.pond_spot(def, curve, oasis, 22.0)
	if mid != Vector3.INF:
		taken.append([Vector2(mid.x, mid.z), 6.0])
		_mesa(grid, Vector3(mid.x, _ground_height(curve, mid, def), mid.z), 0.9)
	var area := curve.length * 2.0 * (MAX_DIST - MIN_DIST)
	_scatter(grid, def, curve, rng, taken, 7, 5.0, _mesa, 16.0, MAX_DIST)
	_scatter(grid, def, curve, rng, taken, int(area / 550.0), 1.4, _cactus)
	_scatter(grid, def, curve, rng, taken, int(area / 1600.0), 1.4, _desert_rock)
	_scatter(grid, def, curve, rng, taken, int(area / 2200.0), 1.0, _bush)
	_scatter(grid, def, curve, rng, taken, 10, 0.6, _pole, 10.6, 12.0)


static func _cactus(grid: VoxelGrid, c: Vector3, r: float) -> void:
	var s := 0.9 + r * 0.6
	var hgt := 3.2 * s
	var green := Color("#3c9d4e")
	var ang := r * 6.0
	var trunk_r := maxf(0.38 * s, grid.voxel_size * 0.5 + 0.001)
	var arm_r := maxf(0.28 * s, grid.voxel_size * 0.5 + 0.001)
	var arms := [[1.0, 1.3 * s, 0.9 * s], [-1.0, 1.9 * s, 0.8 * s]]
	grid.fill_shape(c - Vector3(2, 0, 2), c + Vector3(2, hgt + 0.5, 2),
		func(p: Vector3) -> Variant:
			var dx := p.x - c.x
			var dz := p.z - c.z
			var a := dx * cos(ang) + dz * sin(ang)
			var b := -dx * sin(ang) + dz * cos(ang)
			var h := p.y - c.y
			if Vector2(a, b).length() < trunk_r and h < hgt:
				return Color("#ffe36b") if hash(Vector3i(floori(p.x * 3), floori(p.y * 3), 1)) % 100 > 90 else green
			for arm: Array in arms:
				var sd: float = arm[0]
				var ah: float = arm[1]
				var ln: float = arm[2]
				if absf(b) < arm_r and h > ah - 0.3 and h < ah + 0.25 and a * sd > 0.0 and a * sd < ln:
					return green
				if Vector2(a - sd * ln, b).length() < arm_r and h > ah and h < ah + 1.2 * s:
					return green
			return null)


static func _mesa(grid: VoxelGrid, c: Vector3, r: float) -> void:
	var s := 1.4 + r * 1.2
	var hgt := 2.2 + r * 2.2
	var bands := [Color("#d9774a"), Color("#e89257"), Color("#c9643f")]
	grid.fill_shape(c - Vector3(3 * s, 0, 3 * s), c + Vector3(3 * s, hgt, 3 * s),
		func(p: Vector3) -> Variant:
			var h := p.y - c.y
			var d := Vector2((p.x - c.x) / 1.3, p.z - c.z).length() + (_n(p.x * 0.8, 0.0, p.z * 0.8) - 0.5) * 1.2 + h * 0.12
			if d < 1.6 * s:
				return bands[int(h / 0.55) % 3]
			return null)


static func _palm(grid: VoxelGrid, c: Vector3, r: float) -> void:
	var hgt := 3.6 + r * 1.2
	var lean := 0.5 + r * 0.4
	var la := r * TAU
	var top := Vector3(c.x + cos(la) * lean * hgt * 0.35, c.y + hgt, c.z + sin(la) * lean * hgt * 0.35)
	var trunk_r := maxf(0.26, grid.voxel_size * 0.5 + 0.001)
	grid.fill_shape(c - Vector3(3.5, 0, 3.5), c + Vector3(3.5, hgt + 1.5, 3.5),
		func(p: Vector3) -> Variant:
			var h := (p.y - c.y) / hgt
			if h >= 0.0 and h <= 1.0:
				var cx := c.x + (top.x - c.x) * h * h
				var cz := c.z + (top.z - c.z) * h * h
				if Vector2(p.x - cx, p.z - cz).length() < trunk_r:
					return Color("#b0814f") if int((p.y - c.y) / 0.5) % 2 == 1 else Color("#9a6c40")
			for k in 6:
				var a := k / 6.0 * TAU + r
				var dx := cos(a)
				var dz := sin(a)
				var rx := p.x - top.x
				var rz := p.z - top.z
				var along := rx * dx + rz * dz
				var perp := -rx * dz + rz * dx
				if along < 0.0 or along > 2.4:
					continue
				var fy := top.y + 0.35 - 0.16 * along * along
				if absf(perp) < maxf(0.3 * (1.0 - along / 2.8) + 0.08, grid.voxel_size * 0.5) and absf(p.y - fy) < 0.2:
					return Color("#3fb24a")
			return null)


static func _desert_rock(grid: VoxelGrid, c: Vector3, r: float) -> void:
	var s := 0.7 + r * 1.0
	grid.fill_shape(c - Vector3(1.6 * s, 0.2, 1.6 * s), c + Vector3(1.6 * s, 1.6 * s, 1.6 * s),
		func(p: Vector3) -> Variant:
			var d := Vector3((p.x - c.x) / 1.3, (p.y - c.y) * 1.1, p.z - c.z).length() + (_n(p.x * 2.0 + 4.0, p.y * 2.0, p.z * 2.0) - 0.5) * 0.5
			if d < s:
				return Color("#d99a68") if p.y > c.y + 0.7 * s else Color("#c98a5a")
			return null)


static func _pole(grid: VoxelGrid, c: Vector3, _r: float) -> void:
	grid.fill_shape(c - Vector3(0.5, 0, 0.5), c + Vector3(0.5, 1.1, 0.5),
		func(p: Vector3) -> Variant:
			if Vector2(p.x - c.x, p.z - c.z).length() < 0.42:
				return Color("#f2f2f2") if int((p.y - c.y) / 0.35) % 3 == 1 else Color("#e8412c")
			return null)


# ------------------------------------------------------------------ volcano

const BASALT := Color("#30313a")
const BASALT_TOP := Color("#52546a")
const DEAD_WOOD := Color("#2a2424")
const EMBER := Color("#ff7a1a")
## volcano cone, outside the band
const CONE_RADIUS := 16.0
const CONE_HEIGHT := 13.0


static func _add_volcano(grid: VoxelGrid, def: TrackDef, curve: TrackCurve, start_s: float,
		rng: RandomNumberGenerator, taken: Array) -> void:
	_start_arch(grid, def, curve, start_s, taken, Color("#2b2629"), Color("#d2361f"))
	var lava := LavaMap.new(def, curve)
	if lava.lake != Vector3.INF:
		taken.append([Vector2(lava.lake.x, lava.lake.z), LavaMap.LAKE_RADIUS + 2.0])
	_volcano_cone(grid, volcano_spot(def))
	var area := curve.length * 2.0 * (MAX_DIST - MIN_DIST)
	_scatter(grid, def, curve, rng, taken, int(area / 260.0), 1.3, _basalt_columns, MIN_DIST, MAX_DIST, lava)
	_scatter(grid, def, curve, rng, taken, int(area / 420.0), 1.2, _dead_tree, MIN_DIST, MAX_DIST, lava)
	_scatter(grid, def, curve, rng, taken, int(area / 600.0), 1.4, _lava_rock, MIN_DIST, MAX_DIST, lava)
	_scatter(grid, def, curve, rng, taken, 14, 0.9, _vent, 11.0, 24.0, lava)


## north of the track, beyond the band
static func volcano_spot(def: TrackDef) -> Vector3:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in def.world_points():
		lo = lo.min(Vector2(p.x, p.z))
		hi = hi.max(Vector2(p.x, p.z))
	return Vector3((lo.x + hi.x) * 0.5 + 25.0, 0.0, lo.y - TerrainBuilder.BAND - CONE_RADIUS + 4.0)


static func volcano_smoke(def: TrackDef) -> Node3D:
	var ps := CPUParticles3D.new()
	ps.name = "Smoke"
	ps.position = volcano_spot(def) + Vector3(0, CONE_HEIGHT + 0.5, 0)
	ps.amount = 18
	ps.lifetime = 7.0
	ps.preprocess = 7.0
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	ps.emission_sphere_radius = 1.5
	ps.direction = Vector3(0.3, 1, 0)
	ps.spread = 12.0
	ps.gravity = Vector3(0.4, 0.6, 0)
	ps.initial_velocity_min = 1.2
	ps.initial_velocity_max = 2.0
	ps.scale_amount_min = 2.5
	ps.scale_amount_max = 4.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, 1.6))
	ps.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.25, 0.22, 0.24, 0.75))
	fade.set_color(1, Color(0.35, 0.3, 0.32, 0.0))
	ps.color_ramp = fade
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mesh.material = mat
	ps.mesh = mesh
	return ps


static func _near_lava(lava: LavaMap, p: Vector3, r: float) -> bool:
	if lava.is_lava(p):
		return true
	for k in 6:
		var a := k * TAU / 6.0
		if lava.is_lava(p + Vector3(cos(a), 0, sin(a)) * r):
			return true
	return false


## hollow shell with glowing crater rim
static func _volcano_cone(grid: VoxelGrid, c: Vector3) -> void:
	var v := grid.voxel_size * 3.0
	var shell := v * 1.5
	grid.fill_shape(c - Vector3(CONE_RADIUS, 0, CONE_RADIUS), c + Vector3(CONE_RADIUS, CONE_HEIGHT, CONE_RADIUS),
		func(p: Vector3) -> Variant:
			var d := Vector2(p.x - c.x, p.z - c.z).length()
			var y := p.y - c.y
			var crater := CONE_RADIUS * 0.22
			var outer := CONE_RADIUS * (1.0 - y / CONE_HEIGHT) + (_n(p.x * 0.3, p.y * 0.3, p.z * 0.3) - 0.5) * 2.0
			if d > outer or d < outer - shell * 2.0 and y > 0.5:
				if d < crater + 0.4 and y > CONE_HEIGHT * 0.72 and d >= crater - 0.6:
					return EMBER
				return null
			if d < crater and y > CONE_HEIGHT * 0.75:
				return null
			if y > CONE_HEIGHT * 0.7 and _n(p.x, p.y, p.z) > 0.72:
				return EMBER
			return BASALT_TOP if _n(p.x * 0.5, p.y * 2.0, p.z * 0.5) > 0.55 else BASALT)


static func _basalt_columns(grid: VoxelGrid, c: Vector3, r: float) -> void:
	for k in 4 + int(r * 3.0):
		var a := k * 2.4
		var off := Vector3(cos(a), 0, sin(a)) * (0.2 + k * 0.28)
		var h := 1.0 + _n(c.x + k, 0.0, c.z) * 2.6
		var col := c + off
		grid.fill_shape(col - Vector3(0.4, 0, 0.4), col + Vector3(0.4, h, 0.4),
			func(p: Vector3) -> Variant:
				if Vector2(p.x - col.x, p.z - col.z).length() > 0.36:
					return null
				return BASALT_TOP if p.y > col.y + h - 0.35 else BASALT)


static func _dead_tree(grid: VoxelGrid, c: Vector3, r: float) -> void:
	var h := 2.4 + r * 1.6
	_stick(grid, c, c + Vector3(0, h, 0), 0.3)
	for k in 3:
		var a := r * 6.0 + k * 2.1
		var from := c + Vector3(0, h * (0.5 + k * 0.17), 0)
		_stick(grid, from, from + Vector3(cos(a) * 1.1, 0.8, sin(a) * 1.1), 0.2)


static func _stick(grid: VoxelGrid, a: Vector3, b: Vector3, radius: float) -> void:
	var steps := int(a.distance_to(b) / (grid.voxel_size * 0.5)) + 1
	for k in steps + 1:
		var p := a.lerp(b, float(k) / steps)
		grid.set_voxel(grid.cell_of(p), DEAD_WOOD)
		if radius > 0.25:
			for o in [Vector3(radius, 0, 0), Vector3(0, 0, radius)]:
				grid.set_voxel(grid.cell_of(p + o), DEAD_WOOD)


static func _lava_rock(grid: VoxelGrid, c: Vector3, r: float) -> void:
	var s := 0.7 + r * 1.0
	grid.fill_shape(c - Vector3(1.6 * s, 0.2, 1.6 * s), c + Vector3(1.6 * s, 1.6 * s, 1.6 * s),
		func(p: Vector3) -> Variant:
			var d := Vector3((p.x - c.x) / 1.3, (p.y - c.y) * 1.1, p.z - c.z).length() + (_n(p.x * 2.0 + 4.0, p.y * 2.0, p.z * 2.0) - 0.5) * 0.5
			if d < s:
				if _n(p.x * 3.0, p.y * 3.0, p.z * 3.0) > 0.78:
					return EMBER
				return BASALT_TOP if p.y > c.y + 0.7 * s else BASALT
			return null)


## small mound with a glowing hole
static func _vent(grid: VoxelGrid, c: Vector3, _r: float) -> void:
	grid.fill_shape(c - Vector3(0.9, 0, 0.9), c + Vector3(0.9, 0.7, 0.9),
		func(p: Vector3) -> Variant:
			var d := Vector2(p.x - c.x, p.z - c.z).length()
			var y := p.y - c.y
			if d > 0.85 - y:
				return null
			if d < 0.25:
				return EMBER if y < 0.4 else null
			return BASALT_TOP)


# ------------------------------------------------------------------ forest

static func _add_forest(grid: VoxelGrid, def: TrackDef, curve: TrackCurve, start_s: float,
		rng: RandomNumberGenerator, taken: Array) -> void:
	_start_arch(grid, def, curve, start_s, taken)
	_gate_rocks(grid, def, curve, rng)
	var pond := TerrainBuilder.pond_spot(def, curve)
	if pond != Vector3.INF:
		taken.append([Vector2(pond.x, pond.z), TerrainBuilder.POND_RADIUS + 1.5])
	var area := curve.length * 2.0 * (MAX_DIST - MIN_DIST)
	_scatter(grid, def, curve, rng, taken, int(area / 140.0), 1.9, _pine)
	_scatter(grid, def, curve, rng, taken, int(area / 450.0), 1.6, _round_tree)
	_scatter(grid, def, curve, rng, taken, int(area / 450.0), 1.0, _bush)
	_scatter(grid, def, curve, rng, taken, 16, 1.2, _mushroom, 10.8, 16.0)
	_scatter(grid, def, curve, rng, taken, 12, 1.4, _rock, 11.0, 30.0)
	_scatter(grid, def, curve, rng, taken, 10, 1.6, _log, 11.0, 30.0)


static func _pine(grid: VoxelGrid, c: Vector3, r: float) -> void:
	var s := 0.9 + r * 0.6
	var hgt := 4.6 * s
	var leaf: Color = [Color("#2e8a4a"), Color("#2a7d40"), Color("#3a9a52")][int(r * 3) % 3]
	var trunk_r := maxf(0.25 * s, grid.voxel_size * 0.5 + 0.001)
	grid.fill_shape(c - Vector3(2.2 * s, 0, 2.2 * s), c + Vector3(2.2 * s, hgt + 1, 2.2 * s),
		func(p: Vector3) -> Variant:
			var rd := Vector2(p.x - c.x, p.z - c.z).length()
			var h := p.y - c.y
			if rd < trunk_r and h < 1.2 * s:
				return Color("#7a4a2b")
			if h < 0.8 * s or h > hgt:
				return null
			var tier := (h - 0.8 * s) / (hgt - 0.8 * s)
			var local := fmod(tier * 3.0, 1.0)
			var rr := (1.0 - tier) * 1.9 * s * (0.55 + 0.45 * (1.0 - local))
			if rd < rr:
				return leaf * 0.8 if local > 0.8 and rd > rr - 0.6 else leaf
			return null)


static func _mushroom(grid: VoxelGrid, c: Vector3, r: float) -> void:
	var s := 0.8 + r * 0.9
	var ch := c.y + 1.1 * s
	var cr := 1.0 * s
	var stem_r := maxf(0.35 * s, grid.voxel_size * 0.5 + 0.001)
	grid.fill_shape(c - Vector3(cr + 0.5, 0, cr + 0.5), Vector3(c.x + cr + 0.5, ch + cr, c.z + cr + 0.5),
		func(p: Vector3) -> Variant:
			var rd := Vector2(p.x - c.x, p.z - c.z).length()
			if p.y < ch and rd < stem_r:
				return Color("#fff4e2")
			if p.y >= ch and p.y < ch + cr * 0.8 and Vector2(rd, (p.y - ch) * 1.5).length() < cr:
				return Color.WHITE if hash(Vector3i(floori(p.x / 0.5), floori(p.y / 0.5), floori(p.z / 0.5))) % 100 > 78 else Color("#e8322c")
			return null)


static func _log(grid: VoxelGrid, c: Vector3, r: float) -> void:
	var length := 2.2 + r * 1.6
	var dir := Vector3(cos(r * PI), 0, sin(r * PI))
	var a := c - dir * length * 0.5 + Vector3(0, 0.45, 0)
	var b := c + dir * length * 0.5 + Vector3(0, 0.45, 0)
	_log_segment(grid, a, b, 0.45, true)


## a to b on the centre line
static func _log_segment(grid: VoxelGrid, a: Vector3, b: Vector3, radius: float, cut_ends: bool) -> void:
	var ab := b - a
	var len2 := ab.length_squared()
	var lo := a.min(b) - Vector3(radius + 0.2, radius + 0.2, radius + 0.2)
	var hi := a.max(b) + Vector3(radius + 0.2, radius + 0.2, radius + 0.2)
	lo.y = maxf(lo.y, 0.0)
	grid.fill_shape(lo, hi,
		func(p: Vector3) -> Variant:
			var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
			if (p - (a + ab * t)).length() >= radius:
				return null
			if cut_ends and (t <= 0.0 or t >= 1.0 or t * sqrt(len2) < 0.2 or (1.0 - t) * sqrt(len2) < 0.2):
				return Color("#d9a66b")
			return Color("#7a4a2b") if _n(p.x * 3.0, p.y * 3.0, p.z * 3.0) > 0.35 else Color("#5f3a21"))


static func _rock(grid: VoxelGrid, c: Vector3, r: float) -> void:
	var s := 0.7 + r * 1.0
	grid.fill_shape(c - Vector3(1.6 * s, 0.2, 1.6 * s), c + Vector3(1.6 * s, 1.6 * s, 1.6 * s),
		func(p: Vector3) -> Variant:
			var d := Vector3((p.x - c.x) / 1.3, (p.y - c.y) * 1.1, p.z - c.z).length() + (_n(p.x * 2.0 + 4.0, p.y * 2.0, p.z * 2.0) - 0.5) * 0.5
			if d < s:
				return Color("#a7adb5") if p.y > c.y + 0.7 * s else Color("#9aa0a8")
			return null)


## rocks along a narrow zone form a gate
static func _gate_rocks(grid: VoxelGrid, def: TrackDef, curve: TrackCurve, rng: RandomNumberGenerator) -> void:
	for z in def.narrows:
		var s := z.s_from - 6.0
		while s <= z.s_to + 6.0:
			for side in [-1.0, 1.0]:
				var r := rng.randf_range(0.3, 0.5)
				var size := 0.7 + r
				var p: Vector3 = curve.offset_point(s + rng.randf_range(-1.0, 1.0), side * (def.barrier_offset_at(s) + 0.5 + size * 1.3))
				_rock(grid, Vector3(p.x, 0.0, p.z), r)
			s += 5.5


## posts behind the barriers
static func _start_arch(grid: VoxelGrid, def: TrackDef, curve: TrackCurve, start_s: float, taken: Array,
		post_col := Color("#7a4a2b"), beam_col := Color("#8d5f36")) -> void:
	var c := curve.point_at(start_s) + Vector3(0, def.height_at(start_s), 0)
	var t := curve.tangent_at(start_s)
	var right := curve.right_at(start_s)
	var half := def.barrier_offset_at(start_s) + 0.8
	var top := 4.6
	var hw := def.half_width_at(start_s) + def.curb_width
	for side in [-1.0, 1.0]:
		var pp: Vector3 = c + right * side * half
		taken.append([Vector2(pp.x, pp.z), 1.5])
	var span := right * (half + 0.6)
	grid.fill_shape(c - span - t - Vector3(1, 0, 1), c + span + t + Vector3(1, top + 0.8, 1),
		func(p: Vector3) -> Variant:
			var rel := Vector3(p.x - c.x, 0, p.z - c.z)
			var a := rel.dot(t)
			var b := rel.dot(right)
			if absf(a) > 0.3:
				return null
			if absf(absf(b) - half) < 0.3 and p.y - c.y < top + 0.5:
				return post_col
			if absf(b) < half + 0.4 and p.y >= c.y + top and p.y < c.y + top + 0.5:
				return beam_col
			if absf(b) < hw and p.y - c.y >= top - 0.8 and p.y - c.y < top and absf(a) < 0.18:
				var cell := floori((b + 20.0) / 0.5) + floori(p.y / 0.4)
				return Color("#fafafa") if cell % 2 == 0 else Color("#1d1d24")
			return null)


static func _n(x: float, y: float, z: float) -> float:
	return _noise.get_noise_3d(x, y, z) * 0.5 + 0.5


static func _round_tree(grid: VoxelGrid, c: Vector3, r: float) -> void:
	var s := 0.85 + r * 0.5
	var cr := 1.35 * s
	var cy := c.y + 1.5 * s + cr * 0.6
	var leaf: Color = [Color("#3fae3a"), Color("#56c23d"), Color("#2f9c45")][int(r * 3) % 3]
	var trunk_r := maxf(0.28 * s, grid.voxel_size * 0.5 + 0.001)
	grid.fill_shape(c - Vector3(cr + 1, 0, cr + 1), c + Vector3(cr + 1, cy - c.y + cr + 1, cr + 1),
		func(p: Vector3) -> Variant:
			if Vector2(p.x - c.x, p.z - c.z).length() < trunk_r and p.y < cy:
				return Color("#8a5a3b")
			var d := Vector3(p.x - c.x, (p.y - cy) * 1.1, p.z - c.z).length() + (_n(p.x * 1.3, p.y, p.z * 1.3) - 0.5) * 0.7
			if d < cr:
				return leaf.lightened(0.12) if p.y > cy + cr * 0.3 else leaf
			return null)


static func _bush(grid: VoxelGrid, c: Vector3, r: float) -> void:
	var s := 0.6 + r * 0.5
	grid.fill_shape(c - Vector3(1.4 * s, 0, 1.4 * s), c + Vector3(1.4 * s, 1.6 * s, 1.4 * s),
		func(p: Vector3) -> Variant:
			var d := Vector3(p.x - c.x, (p.y - c.y) * 1.3, p.z - c.z).length() + (_n(p.x * 2.0, p.y, p.z * 2.0) - 0.5) * 0.5
			if d < 1.1 * s:
				return Color("#ff5ea8") if _n(p.x * 7.0, p.y * 7.0, p.z * 7.0) > 0.82 else Color("#4cb544")
			return null)


static func _cone(grid: VoxelGrid, c: Vector3, _r: float) -> void:
	grid.fill_shape(c - Vector3(0.6, 0, 0.6), c + Vector3(0.6, 1.1, 0.6),
		func(p: Vector3) -> Variant:
			var h := p.y - c.y
			var rd := Vector2(p.x - c.x, p.z - c.z).length()
			if h < 0.33 and rd < 0.5:
				return Color("#ff7a1a")
			if rd < maxf(0.4 * (1.0 - h / 1.1), 0.17):
				return Color.WHITE if (h > 0.5 and h < 0.75) else Color("#ff7a1a")
			return null)


static func _flag(grid: VoxelGrid, c: Vector3, col: Color) -> void:
	grid.fill_shape(c - Vector3(0.2, 0, 0.2), c + Vector3(1.4, 3.2, 0.2),
		func(p: Vector3) -> Variant:
			if absf(p.x - c.x) < 0.17 and absf(p.z - c.z) < 0.17:
				return Color("#eeeeee")
			if p.x > c.x and p.x < c.x + 1.3 and p.y > c.y + 2.2 and p.y < c.y + 3.0 and absf(p.z - c.z) < 0.17:
				return col
			return null)


## rows rise away from the track
static func _grandstand(grid: VoxelGrid, curve: TrackCurve, s: float, side: float, off: float, taken: Array) -> void:
	var t := curve.tangent_at(s)
	var away := curve.right_at(s) * side
	var front := curve.offset_point(s, side * (off + 1.5))
	var length := 16.0
	var depth := 3.3
	var corners := [front - t * length / 2, front + t * length / 2,
		front - t * length / 2 + away * depth, front + t * length / 2 + away * depth]
	for k in corners:
		if curve.nearest(k, 30.0)["distance"] < off + 1.0:
			return
	var lo: Vector3 = corners[0]
	var hi: Vector3 = corners[0]
	for k in corners:
		lo = lo.min(k)
		hi = hi.max(k)
	taken.append([Vector2((lo.x + hi.x) / 2, (lo.z + hi.z) / 2), maxf(hi.x - lo.x, hi.z - lo.z) / 2 + 1.0])
	var crowd := [Color("#ff4d6d"), Color("#3fa7ff"), Color("#ffd23f"), Color("#8f6bff"), Color("#22c55e")]
	grid.fill_shape(Vector3(lo.x, 0, lo.z), Vector3(hi.x, 4.6, hi.z),
		func(p: Vector3) -> Variant:
			var rel := Vector3(p.x - front.x, 0, p.z - front.z)
			var a := rel.dot(t)
			var b := rel.dot(away)
			if absf(a) > length / 2 or b < 0.0 or b > depth:
				return null
			var row := int(b / 0.8)
			var step_top := 0.6 + row * 0.7
			var h := p.y
			if h < step_top:
				return Color("#f2efe8") if h > step_top - 0.34 else Color("#cfd6e3")
			# 2-voxel body + head on every second cell
			var cell := int(floor((a + length) / 0.66))
			var lane_ok := fmod(b, 0.8) < 0.4
			if lane_ok and h < step_top + 1.0 and row <= 3 and hash(Vector2i(cell, row)) % 100 < 65 and cell % 2 == 0:
				if h > step_top + 0.66:
					return Color("#ffd9b0")
				return crowd[hash(Vector2i(cell, row * 7)) % crowd.size()]
			if h > 4.2 and h < 4.6:
				return Color("#e8412c") if int(floor((a + length) / 1.5)) % 2 == 0 else Color.WHITE
			if h <= 4.2 and b > depth - 0.35 and (absf(a) > length / 2 - 0.35 or absf(a) < 0.2):
				return Color("#cfd6e3")
			return null)
