class_name TerrainBuilder
extends RefCounted
## Voxel ground band around the track, chunked.

const VOXEL := 0.33
const BAND := 36.0
const FLAT_UNTIL := 11.0
const CHUNK := 16.0

const COLORS := {
	"track": [Color("#6cc24a"), Color("#5cb43e")],
	"forest": [Color("#4f9e3a"), Color("#3f8a30")],
	"desert": [Color("#e9b465"), Color("#dca657")],
	"volcano": [Color("#45454f"), Color("#393943")],
}


const FLOWERS := [Color("#ff5ea8"), Color("#ffd23f"), Color("#ffffff"), Color("#8f6bff")]
const FOREST_DIRT := Color("#6b4329")
const WATER := Color("#3aa7d9")
const SHORE := Color("#6db34a")
const POND_RADIUS := 4.5
const DESERT_EDGE := Color("#c9874d")
const DESERT_WATER := Color("#2fc4e8")
const DESERT_SHORE := Color("#d9b56a")
const VOLCANO_ASH := Color("#66626a")
const LAVA := [Color("#d93000"), Color("#f05200"), Color("#ff7a10")]
## hills fade out over this distance next to a lane
const LANE_BLEND := 2.5


## infield spot farthest from the track; Vector3.INF if none
static func pond_spot(def: TrackDef, curve: TrackCurve, avoid := Vector3.INF, avoid_r := 0.0, radius := POND_RADIUS) -> Vector3:
	if def.world == "track":
		return Vector3.INF
	var poly := PackedVector2Array()
	for p in def.world_points():
		poly.append(Vector2(p.x, p.z))
	var best := Vector3.INF
	var best_d := 0.0
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in poly:
		lo = lo.min(p)
		hi = hi.max(p)
	var x := lo.x
	while x <= hi.x:
		var z := lo.y
		while z <= hi.y:
			var free := avoid == Vector3.INF or Vector2(x - avoid.x, z - avoid.z).length() > avoid_r
			if free and Geometry2D.is_point_in_polygon(Vector2(x, z), poly):
				var d: float = curve.nearest(Vector3(x, 0, z), BAND)["distance"]
				var limit := BAND - radius - 2.0
				if d <= limit and d > best_d:
					best_d = d
					best = Vector3(x, 0, z)
			z += 2.0
		x += 2.0
	return best if best_d >= def.barrier_offset() + radius + 4.0 else Vector3.INF


## d: distance from centre line; g: 0..1 noise
static func height(def: TrackDef, d: float, g: float) -> float:
	if d <= FLAT_UNTIL:
		return 0.0
	if def.world == "forest":
		return minf(1.3, (d - FLAT_UNTIL) * 0.25) * (0.5 + g)
	if def.world == "desert":
		return minf(1.4, (d - FLAT_UNTIL) * 0.25) * (0.5 + g)
	if def.world == "volcano":
		return minf(2.6, (d - FLAT_UNTIL) * 0.3) * (0.5 + g)
	return minf(0.66, (d - FLAT_UNTIL) * 0.2)


## hills plus dune ridge
static func ground_height(def: TrackDef, d: float, s: float, g: float) -> float:
	var h := height(def, d, g)
	var dune := def.height_at(s)
	if dune > 0.0:
		var near := def.barrier_offset() + 4.0
		var fade := 1.0 if d <= near else clampf(1.0 - (d - near) / (BAND - near), 0.0, 1.0)
		h = maxf(h, dune * fade)
	return h


static func ground_noise(def: TrackDef) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = def.seed
	noise.frequency = 0.05
	return noise


static func build_grid(def: TrackDef, curve: TrackCurve) -> VoxelGrid:
	var grid := VoxelGrid.new(VOXEL)
	var forest := def.world == "forest"
	var desert := def.world == "desert"
	var volcano := def.world == "volcano"
	var pond := pond_spot(def, curve) if forest or desert else Vector3.INF
	var lava := LavaMap.new(def, curve) if volcano else null
	var lanes := ShortcutLane.of(def, curve)
	var noise := ground_noise(def)
	var cols: Array = COLORS[def.world]
	var r := _bounds(def)
	for ix in range(floori(r.position.x / VOXEL), ceili(r.end.x / VOXEL)):
		for iz in range(floori(r.position.y / VOXEL), ceili(r.end.y / VOXEL)):
			var x := (ix + 0.5) * VOXEL
			var z := (iz + 0.5) * VOXEL
			if lava and lava.is_lava(Vector3(x, 0, z)):
				continue  # open to the lava grid
			var n: Dictionary = curve.nearest(Vector3(x, 0, z), BAND)
			var d: float = n["distance"]
			if d > BAND:
				continue
			var g := noise.get_noise_2d(x, z) * 0.5 + 0.5
			var h := ground_height(def, d, n["s"], g)
			var under_road := d <= def.half_width_at(n["s"]) + def.curb_width + 0.3
			var col: Color
			var hw := def.half_width_at(n["s"])
			if d <= hw + 0.3:
				col = cols[1]
			elif def.world == "track":
				col = cols[0] if posmod(floori((x + z * 0.15) / 3.0), 2) == 0 else cols[1]
			elif desert:
				col = cols[0] if g > 0.55 else cols[1]
				var edge := d - hw - def.curb_width
				if edge < 1.0:
					col = DESERT_EDGE.lerp(cols[0], clampf(edge / 1.0, 0.0, 1.0))
			elif volcano:
				col = cols[0] if g > 0.5 else cols[1]
				var edge := d - hw - def.curb_width
				if edge < 1.5:
					col = VOLCANO_ASH.lerp(cols[0], clampf(edge / 1.5, 0.0, 1.0))
			elif forest:
				col = cols[0] if g > 0.5 else cols[1]
				if hash(Vector2i(ix, iz)) % 1000 < 15:
					col = FLOWERS[hash(Vector2i(iz, ix)) % FLOWERS.size()]
				var edge := d - hw - def.curb_width
				if edge < 1.2:
					col = FOREST_DIRT.lerp(cols[0], clampf(edge / 1.2, 0.0, 1.0))
			else:
				col = cols[0]
			var water := false
			if pond != Vector3.INF:
				var dp := Vector2(x - pond.x, z - pond.z).length() + (g - 0.5) * 1.2
				if dp < POND_RADIUS:
					water = true
					h = 0.0
					col = DESERT_WATER if desert else WATER
				elif dp < POND_RADIUS + 1.2:
					h = minf(h, 0.2)
					col = DESERT_SHORE if desert else SHORE
			if not under_road and d > hw + def.curb_width:
				for lane in lanes:
					var ld := lane.distance(Vector3(x, 0, z))
					if ld <= lane.half_width + 0.3:  # flat, normal ground colour
						h = 0.0
					elif ld < lane.half_width + LANE_BLEND:
						h *= (ld - lane.half_width - 0.3) / (LANE_BLEND - 0.3)
			var top_iy := roundi(h / VOXEL) - 1  # water: one voxel below the shore
			if under_road:
				top_iy = floori(h / VOXEL + 0.001) - 1  # stay below the smooth road surface
			for iy in range(-1, top_iy + 1):
				grid.set_voxel(Vector3i(ix, iy, iz), col)
	return grid


## lava cells one voxel deep at LavaMap.LEVEL; empty outside the volcano
static func build_lava_grid(def: TrackDef, curve: TrackCurve) -> VoxelGrid:
	var grid := VoxelGrid.new(VOXEL)
	if def.world != "volcano":
		return grid
	var lava := LavaMap.new(def, curve)
	var noise := ground_noise(def)
	var r := _bounds(def)
	var top := roundi(LavaMap.LEVEL / VOXEL) - 1
	for ix in range(floori(r.position.x / VOXEL), ceili(r.end.x / VOXEL)):
		for iz in range(floori(r.position.y / VOXEL), ceili(r.end.y / VOXEL)):
			var x := (ix + 0.5) * VOXEL
			var z := (iz + 0.5) * VOXEL
			if lava.is_lava(Vector3(x, 0, z)):
				var g := noise.get_noise_2d(x * 2.0, z * 2.0) * 0.5 + 0.5
				grid.set_voxel(Vector3i(ix, top, iz), LAVA[clampi(int(g * LAVA.size()), 0, LAVA.size() - 1)])
	return grid


static func lava_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://track/lava.gdshader")
	return m


static func _bounds(def: TrackDef) -> Rect2:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in def.world_points():
		lo = lo.min(Vector2(p.x, p.z))
		hi = hi.max(Vector2(p.x, p.z))
	lo -= Vector2(BAND + 4, BAND + 4)
	hi += Vector2(BAND + 4, BAND + 4)
	return Rect2(lo, hi - lo)


static func build_chunks(grid: VoxelGrid, mat: Material = null) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var buckets := grid.bucket_by_chunk(int(round(CHUNK / grid.voxel_size)))
	if mat == null:
		mat = VoxelMaterial.get_shared(grid.voxel_size, true)
	for key: Vector2i in buckets:
		var mesh := VoxelMesher.build_keys(grid, buckets[key])
		if mesh.get_surface_count() == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.name = "Chunk_%d_%d" % [key.x, key.y]
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		out.append(mi)
	return out


static func ground_plane(def: TrackDef) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "GroundPlane"
	var pm := PlaneMesh.new()
	pm.size = Vector2(2000, 2000)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = COLORS[def.world][1]
	m.roughness = 1.0
	mi.material_override = m
	mi.position.y = -0.02
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
