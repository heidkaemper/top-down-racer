class_name BarrierBuilder
extends RefCounted

const SPACING := 1.0
const THICKNESS := 0.8
const HEIGHT := 1.5
## gap between lane gravel and its barrier
const LANE_MARGIN := 1.0


## cut near other track parts and shortcut lanes; lanes get own barriers

static func barrier_points(def: TrackDef, curve: TrackCurve) -> Array[PackedVector3Array]:
	var lines: Array[PackedVector3Array] = []
	var lanes := ShortcutLane.of(def, curve)
	var n := int(curve.length / SPACING)
	for side in [-1.0, 1.0]:
		var current := PackedVector3Array()
		var first_line_index := lines.size()
		var starts_kept := false
		for i in n:
			var s := i * SPACING
			var off := def.barrier_offset_at(s)
			var p := curve.offset_point(s, side * off)
			var keep: bool = curve.nearest(p, off + 5.0)["distance"] >= off - 0.05
			for lane in lanes:  # gap for a shortcut lane
				keep = keep and lane.distance(p) > lane.half_width + LANE_MARGIN
			if i == 0:
				starts_kept = keep
			if keep:
				current.append(p)
			elif current.size() > 0:
				lines.append(current)
				current = PackedVector3Array()
		if current.size() > 0:
			# close the loop
			if starts_kept and lines.size() > first_line_index:
				var joined := current.duplicate()
				joined.append_array(lines[first_line_index])
				lines[first_line_index] = joined
			elif starts_kept and lines.size() == first_line_index:
				current.append(current[0])
				lines.append(current)
			else:
				lines.append(current)
	for lane in lanes:
		lines.append_array(_lane_sides(lane, def, curve))
	return lines


## only outside the track barriers; overlaps one step so there is no gap
static func _lane_sides(lane: ShortcutLane, def: TrackDef, curve: TrackCurve) -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	var dir := lane.b - lane.a
	var length := dir.length()
	dir /= length
	var side := dir.cross(Vector3.UP)
	var n := int(ceil(length / SPACING))
	for sgn in [-1.0, 1.0]:
		var pts: Array[Vector3] = []
		var keep: Array[bool] = []
		for i in n + 1:
			var p: Vector3 = lane.a + dir * minf(i * SPACING, length) + side * sgn * (lane.half_width + LANE_MARGIN)
			var near: Dictionary = curve.nearest(p)
			pts.append(p)
			keep.append(near["distance"] >= def.barrier_offset_at(near["s"]) - 0.05)
		var current := PackedVector3Array()
		for i in pts.size():
			var inside: bool = keep[i] or (i > 0 and keep[i - 1]) or (i + 1 < pts.size() and keep[i + 1])
			if inside:
				current.append(pts[i])
			elif current.size() > 0:
				out.append(current)
				current = PackedVector3Array()
		if current.size() > 1:
			out.append(current)
	return out


static func build(def: TrackDef, curve: TrackCurve) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Barriers"
	var mat := PhysicsMaterial.new()
	mat.bounce = 0.3
	mat.friction = 0.0
	body.physics_material_override = mat
	for line in barrier_points(def, curve):
		for i in line.size() - 1:
			var a := line[i]
			var b := line[i + 1]
			var len := a.distance_to(b)
			if len < 0.01:
				continue
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(THICKNESS, HEIGHT, len + 0.3)
			shape.shape = box
			var mid := (a + b) * 0.5 + Vector3(0, HEIGHT * 0.5, 0)
			shape.transform = Transform3D(Basis.looking_at(b - a, Vector3.UP), mid)
			body.add_child(shape)
	return body


## tyre stacks, voxel
static func add_visuals(grid: VoxelGrid, def: TrackDef, curve: TrackCurve) -> void:
	if def.world == "forest":
		_add_logs(grid, def, curve)
		return
	if def.world == "desert":
		_add_wall(grid, def, curve)
		return
	if def.world == "volcano":
		_add_wall(grid, def, curve, [Color("#5c5560"), Color("#4f4953"), Color("#69626d")], true)
		for b in def.bridges:
			_add_bridge(grid, def, curve, b)
		return
	var k := 0
	for line in barrier_points(def, curve):
		var acc := 0.0
		for i in line.size() - 1:
			var a := line[i]
			var b := line[i + 1]
			var seg := a.distance_to(b)
			while acc < seg:
				var p := a.lerp(b, acc / seg)
				_tyre_stack(grid, p, k)
				k += 1
				acc += 0.66
			acc -= seg


static func _tyre_stack(grid: VoxelGrid, c: Vector3, k: int) -> void:
	var red := k % 2 == 0
	grid.fill_shape(c + Vector3(-0.5, 0.0, -0.5), c + Vector3(0.5, 0.95, 0.5),
		func(p: Vector3) -> Variant:
			var r := Vector2(p.x - c.x, p.z - c.z).length()
			if r > 0.42:
				return null
			var layer := int((p.y - c.y) / 0.33)
			if layer == 2:
				return Color("#e8412c") if red else Color("#f7f7f7")
			return Color("#26262e"))


## forest: lying trunks, ~4 units each
static func _add_logs(grid: VoxelGrid, def: TrackDef, curve: TrackCurve) -> void:
	for line in barrier_points(def, curve):
		var i := 0
		while i < line.size() - 1:
			var j := mini(i + 4, line.size() - 1)
			var ha := def.height_at(curve.nearest(line[i], 20.0)["s"])
			var hb := def.height_at(curve.nearest(line[j], 20.0)["s"])
			PropsBuilder._log_segment(grid, line[i] + Vector3(0, 0.45 + ha, 0), line[j] + Vector3(0, 0.45 + hb, 0), 0.45, true)
			i = j


## desert: low sandstone wall, ~2-unit blocks
static func _add_wall(grid: VoxelGrid, def: TrackDef, curve: TrackCurve,
		cols := [Color("#d9a066"), Color("#c98a5a"), Color("#e3b07a")], skip_bridges := false) -> void:
	var k := 0
	for line in barrier_points(def, curve):
		var i := 0
		while i < line.size() - 1:
			var j := mini(i + 2, line.size() - 1)
			var a := line[i]
			var b := line[j]
			var ms: float = curve.nearest((a + b) * 0.5, 20.0)["s"]
			if skip_bridges and _bridge_at(def, ms, 1.0) != null:
				i = j
				continue
			var h := def.height_at(ms)
			var col: Color = cols[k % cols.size()]
			var dir := (b - a).normalized()
			var lo := a.min(b) - Vector3(0.6, 0, 0.6)
			var hi := a.max(b) + Vector3(0.6, 0, 0.6)
			lo.y = 0.0
			hi.y = h + 0.95
			grid.fill_shape(lo, hi,
				func(p: Vector3) -> Variant:
					var rel := Vector3(p.x - a.x, 0, p.z - a.z)
					var along := rel.dot(dir)
					var side := absf(rel.dot(dir.cross(Vector3.UP)))
					if along < 0.05 or along > a.distance_to(b) - 0.05 or side > 0.45 or p.y > h + 0.9:
						return null
					return col.darkened(0.12) if p.y > h + 0.6 else col)
			k += 1
			i = j


static func _bridge_at(def: TrackDef, s: float, margin := 0.0) -> Bridge:
	for b in def.bridges:
		if s >= b.s_from - margin and s <= b.s_to + margin:
			return b
	return null


const DECK := Color("#7a6e6a")
const DECK_DARK := Color("#5d5452")
const PARAPET := Color("#8a7f7a")
const PARAPET_TOP := Color("#d2361f")


## arched stone deck under the road plus railing posts on the barrier line
static func _add_bridge(grid: VoxelGrid, def: TrackDef, curve: TrackCurve, b: Bridge) -> void:
	var v := grid.voxel_size
	var half := (b.s_to - b.s_from) * 0.5 + 1.0
	var s := b.s_from - 1.0
	while s <= b.s_to + 1.0:
		var h := def.height_at(s)
		var off := def.barrier_offset_at(s) + 0.5
		var c := curve.point_at(s)
		var r := curve.right_at(s)
		var u := absf(s - b.mid()) / half
		var bottom := maxf(LavaMap.LEVEL + v, h - 0.6 - 2.0 * u * u * u)
		var lat := -off
		while lat <= off:
			var p := c + r * lat
			var edge := absf(lat) > off - 0.6
			var y := bottom
			while y < h - v:  # top cell stays below the road
				grid.set_voxel(grid.cell_of(Vector3(p.x, y, p.z)), DECK_DARK if y < h - 0.4 else DECK)
				y += v
			if edge:
				var top := h + 0.9
				y = h - 0.05
				while y < top:
					grid.set_voxel(grid.cell_of(Vector3(p.x, y, p.z)), PARAPET_TOP if y > top - v else PARAPET)
					y += v
			lat += v * 0.5
		s += v * 0.5
