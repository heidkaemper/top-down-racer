class_name RoadMeshBuilder
extends RefCounted
## Road mesh. Painted = smooth, anything with height = blocks.

const STEP := 0.5
const ROAD := Color("#5d6170")
const LINE := Color("#f4f4f4")
const CURB_A := Color("#e8412c")
const CURB_B := Color("#f7f7f7")
const SKID := Color("#15151a")
const SKID_LANES := [-1.9, -1.4, -0.3, 0.9, 1.4, 2.1]
const FOREST_ROAD := Color("#b07a48")
const FOREST_EDGE := Color("#8d5f36")
const FOREST_SKID := Color("#5a3a20")
const DESERT_ROAD := Color("#8b7c74")
const DESERT_CURB_A := Color("#ff8a1f")
const DESERT_CURB_B := Color("#fff4e0")
const DESERT_EDGE_LINE := Color("#d8c9a6")
const DESERT_CENTRE := Color("#ffd23f")
const VOLCANO_ROAD := Color("#55535c")
const VOLCANO_LINE := Color("#b8aca6")
const VOLCANO_EDGE := Color("#3e3b42")
## curbs: separate blocks bent along the curve
const BLOCK_LEN := 0.6
const BLOCK_GAP := 0.05


static func build(def: TrackDef, curve: TrackCurve, start_s: float) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var hw := def.half_width_at(start_s)  # start line width
	var w := def.half_width_at
	var noise := FastNoiseLite.new()
	noise.seed = def.seed
	noise.frequency = 0.15

	var forest := def.world == "forest"
	var desert := def.world == "desert"
	var volcano := def.world == "volcano"
	var road := _Strip.new(curve, def.height_at)
	var road_col := FOREST_ROAD if forest else (DESERT_ROAD if desert else (VOLCANO_ROAD if volcano else ROAD))
	road.add(func(s: float) -> float: return -w.call(s), w, 0.02, func(s: float) -> Variant:
		return road_col * (1.0 + noise.get_noise_1d(s) * (0.1 if forest else 0.06)), 0.0, curve.length, STEP)
	out.append(road.instance("Asphalt", _asphalt_material()))

	if forest or volcano:
		# flat edge strip instead of curbs
		var edge := _Strip.new(curve, def.height_at)
		var cw := def.curb_width
		var edge_base := FOREST_EDGE if forest else VOLCANO_EDGE
		var edge_col := func(s: float) -> Variant: return edge_base * (1.0 + noise.get_noise_1d(s * 2.0 + 99.0) * 0.08)
		edge.add(w, func(s: float) -> float: return w.call(s) + cw, 0.03, edge_col, 0.0, curve.length, STEP)
		edge.add(func(s: float) -> float: return -w.call(s) - cw, func(s: float) -> float: return -w.call(s), 0.03, edge_col, 0.0, curve.length, STEP)
		out.append(edge.instance("EdgeStrips", _flat_material()))

	var lines := _Strip.new(curve, def.height_at)
	var line_col := DESERT_EDGE_LINE if desert else (VOLCANO_LINE if volcano else LINE)
	lines.add(func(s: float) -> float: return w.call(s) - 0.42, func(s: float) -> float: return w.call(s) - 0.22, 0.03, func(_s: float) -> Variant: return line_col, 0.0, curve.length, STEP)
	lines.add(func(s: float) -> float: return -w.call(s) + 0.22, func(s: float) -> float: return -w.call(s) + 0.42, 0.03, func(_s: float) -> Variant: return line_col, 0.0, curve.length, STEP)
	if desert:
		lines.add(-0.1, 0.1, 0.03, func(s: float) -> Variant: return DESERT_CENTRE if fmod(s, 4.0) < 2.2 else null, 0.0, curve.length, 0.5)
	if not forest:
		out.append(lines.instance("EdgeLines", _flat_material()))

	if not forest and not volcano:
		var curbs := _Strip.new(curve, def.height_at)
		var cw := def.curb_width
		var ca := DESERT_CURB_A if desert else CURB_A
		var cb := DESERT_CURB_B if desert else CURB_B
		var stripe := func(s: float) -> Variant: return ca if int(floor(s / 1.2)) % 2 == 0 else cb
		var outer_r := func(s: float) -> float: return w.call(s) + cw
		var outer_l := func(s: float) -> float: return -w.call(s) - cw
		var inner_l := func(s: float) -> float: return -w.call(s)
		for i in int(curve.length / BLOCK_LEN):
			var s0 := i * BLOCK_LEN
			var col: Color = stripe.call(s0 + 0.01)
			for lane in [[w, outer_r], [outer_l, inner_l]]:
				curbs.block(lane[0], lane[1], def.curb_height, col, s0 + BLOCK_GAP * 0.5, s0 + BLOCK_LEN - BLOCK_GAP * 0.5)
		var curb_mi := curbs.instance("Curbs", _flat_material())
		curb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		out.append(curb_mi)

	var checker := _Strip.new(curve, def.height_at)
	var q := 0.45
	var k := 0
	var lat := -hw
	while lat < hw - 0.01:
		var kk := k
		checker.add(lat, minf(hw, lat + q), 0.035, func(s: float) -> Variant:
			var cell := int(floor((curve.wrap_s(s - start_s) + 0.001) / q))
			return Color("#fafafa") if (cell + kk) % 2 == 1 else Color("#1d1d24"), start_s, start_s + 1.8, q)
		lat += q
		k += 1
	out.append(checker.instance("StartLine", _flat_material()))

	var skid := _Strip.new(curve, def.height_at)
	for li in SKID_LANES.size():
		var lane: float = SKID_LANES[li]
		skid.add(lane - 0.11, lane + 0.11, 0.032, func(s: float) -> Variant:
			if _curvature(curve, s) > 0.12 and noise.get_noise_2d(s * 1.5, li * 40.0) > 0.0:
				return FOREST_SKID if forest else SKID
			return null, 0.0, curve.length, STEP)
	var skid_mat := _flat_material()
	skid_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skid_mat.albedo_color = Color(1, 1, 1, 0.22 if forest else 0.16)
	out.append(skid.instance("SkidMarks", skid_mat))
	return out


static func _curvature(curve: TrackCurve, s: float) -> float:
	var a := curve.tangent_at(s - 3.0)
	var b := curve.tangent_at(s + 3.0)
	return absf(a.signed_angle_to(b, Vector3.UP))


static func _flat_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.85
	return m


static func _asphalt_material() -> StandardMaterial3D:
	var m := _flat_material()
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	var n := FastNoiseLite.new()
	n.frequency = 0.35
	tex.noise = n
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.82, 0.82, 0.82))
	ramp.set_color(1, Color(1, 1, 1))
	tex.color_ramp = ramp
	m.albedo_texture = tex
	m.uv1_scale = Vector3(0.3, 0.3, 0.3)
	m.roughness = 0.9
	return m


class _Strip:
	var curve: TrackCurve
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()

	var height: Callable  ## s -> road height

	func _init(c: TrackCurve, h: Callable) -> void:
		curve = c
		height = h

	## fixed lateral offset or Callable(s) -> float
	func add(lat_a: Variant, lat_b: Variant, y: float, color_fn: Callable, s_from: float, s_to: float, step: float) -> void:
		var s := s_from
		while s < s_to - 0.0001:
			var s2 := minf(s + step, s_to)
			var c = color_fn.call(s + (s2 - s) * 0.5)
			if c != null:
				var la := _lat(lat_a, s)
				var lb := _lat(lat_b, s)
				var la2 := _lat(lat_a, s2)
				var lb2 := _lat(lat_b, s2)
				var ya: float = y + height.call(s)
				var yb: float = y + height.call(s2)
				var a0 := curve.offset_point(s, la) + Vector3(0, ya, 0)
				var a1 := curve.offset_point(s, lb) + Vector3(0, ya, 0)
				var b0 := curve.offset_point(s2, la2) + Vector3(0, yb, 0)
				var b1 := curve.offset_point(s2, lb2) + Vector3(0, yb, 0)
				# tilt the normal with the dune slope for lighting
				var rise := (yb - ya) / maxf(s2 - s, 0.001)
				var up := (Vector3.UP - curve.tangent_at((s + s2) * 0.5) * rise).normalized()
				_quad(a0, a1, b1, b0, up, c, [Vector2(la, s), Vector2(lb, s), Vector2(lb2, s2), Vector2(la2, s2)])
			s = s2

	## all four sides plus top, bent along the curve
	func block(lat_a: Variant, lat_b: Variant, y: float, col: Color, s0: float, s1: float) -> void:
		var steps := maxi(1, int(ceil((s1 - s0) / 0.3)))
		var dark := col * 0.72
		dark.a = 1.0
		var side := col * 0.86
		side.a = 1.0
		for k in steps:
			var sa := lerpf(s0, s1, float(k) / steps)
			var sb := lerpf(s0, s1, float(k + 1) / steps)
			var ha: float = height.call(sa)
			var hb: float = height.call(sb)
			var a0 := curve.offset_point(sa, _lat(lat_a, sa)) + Vector3(0, ha, 0)
			var a1 := curve.offset_point(sa, _lat(lat_b, sa)) + Vector3(0, ha, 0)
			var b0 := curve.offset_point(sb, _lat(lat_a, sb)) + Vector3(0, hb, 0)
			var b1 := curve.offset_point(sb, _lat(lat_b, sb)) + Vector3(0, hb, 0)
			var up := Vector3(0, y, 0)
			var r := curve.right_at((sa + sb) * 0.5)
			_quad(a0 + up, a1 + up, b1 + up, b0 + up, Vector3.UP, col, [])
			_quad(a1, b1, b1 + up, a1 + up, r, side, [])
			_quad(a0, b0, b0 + up, a0 + up, -r, side, [])
			if k == 0:
				_quad(a0, a1, a1 + up, a0 + up, -curve.tangent_at(sa), dark, [])
			if k == steps - 1:
				_quad(b0, b1, b1 + up, b0 + up, curve.tangent_at(sb), dark, [])

	static func _lat(v: Variant, s: float) -> float:
		return v.call(s) if v is Callable else float(v)

	func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color, uv: Array) -> void:
		var pts := [a, b, c, a, c, d]
		var uvp := [0, 1, 2, 0, 2, 3]
		# Godot front faces are clockwise
		if (b - a).cross(c - a).dot(n) > 0.0:
			pts = [a, c, b, a, d, c]
			uvp = [0, 2, 1, 0, 3, 2]
		for i in 6:
			verts.append(pts[i])
			normals.append(n)
			colors.append(col)
			uvs.append(uv[uvp[i]] if uv.size() == 4 else Vector2.ZERO)

	func instance(node_name: String, mat: Material) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.name = node_name
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if verts.is_empty():
			return mi
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, mat)
		mi.mesh = mesh
		return mi
