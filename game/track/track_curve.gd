class_name TrackCurve
extends RefCounted
## Closed flat centre line; lateral > 0 = right of driving direction.

const SAMPLE_STEP := 0.25
const HASH_CELL := 4.0

var length := 0.0
var curve: Curve3D
var _pts := PackedVector3Array()
var _cum := PackedFloat32Array()  # arc length per sample
var _hash := {}  # Vector2i -> PackedInt32Array


static func from_def(def: TrackDef) -> TrackCurve:
	return from_points(def.world_points())


static func from_points(points: PackedVector3Array) -> TrackCurve:
	var tc := TrackCurve.new()
	var c := Curve3D.new()
	c.bake_interval = SAMPLE_STEP
	var n := points.size()
	for i in n + 1:
		var p := points[i % n]
		var out_h := (points[(i + 1) % n] - points[(i - 1 + n) % n]) / 6.0
		c.add_point(p, -out_h, out_h)
	tc.curve = c
	var baked := c.get_baked_points()
	# drop duplicated closing point
	if baked.size() > 1 and baked[0].distance_to(baked[baked.size() - 1]) < SAMPLE_STEP * 0.5:
		baked.resize(baked.size() - 1)
	tc._pts = baked
	var acc := 0.0
	for i in baked.size():
		tc._cum.append(acc)
		acc += Vector2(baked[i].x, baked[i].z).distance_to(Vector2(baked[(i + 1) % baked.size()].x, baked[(i + 1) % baked.size()].z))
	tc.length = acc
	for i in baked.size():
		var k := tc._cell(baked[i])
		if not tc._hash.has(k):
			tc._hash[k] = PackedInt32Array()
		tc._hash[k].append(i)
	return tc


func sample_count() -> int:
	return _pts.size()


func wrap_s(s: float) -> float:
	return fposmod(s, length)


func point_at(s: float) -> Vector3:
	var i := _index_at(wrap_s(s))
	var a := _pts[i]
	var b := _pts[(i + 1) % _pts.size()]
	var seg := _seg_len(i)
	var t := 0.0 if seg <= 0.0 else (wrap_s(s) - _cum[i]) / seg
	return a.lerp(b, clampf(t, 0.0, 1.0))


func tangent_at(s: float) -> Vector3:
	var i := _index_at(wrap_s(s))
	return _tangent_i(i)


func right_at(s: float) -> Vector3:
	return tangent_at(s).cross(Vector3.UP)


func offset_point(s: float, lateral: float) -> Vector3:
	return point_at(s) + right_at(s) * lateral


## {s, lateral, distance}; distance = INF beyond max_dist
func nearest(pos: Vector3, max_dist := 40.0) -> Dictionary:
	var best_i := -1
	var best_d2 := INF
	var c := _cell(pos)
	var rings := int(ceil(max_dist / HASH_CELL)) + 1
	for r in rings + 1:
		if best_i >= 0 and sqrt(best_d2) < (r - 1) * HASH_CELL:
			break
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var k := c + Vector2i(dx, dz)
				if not _hash.has(k):
					continue
				for i in _hash[k]:
					var p := _pts[i]
					var d2 := (p.x - pos.x) * (p.x - pos.x) + (p.z - pos.z) * (p.z - pos.z)
					if d2 < best_d2:
						best_d2 = d2
						best_i = i
	if best_i < 0 or sqrt(best_d2) > max_dist + HASH_CELL:
		return {"s": 0.0, "lateral": 0.0, "distance": INF}
	var n := _pts.size()
	var best := {"s": _cum[best_i], "lateral": 0.0, "distance": sqrt(best_d2)}
	var best_dist := INF
	for i in [(best_i - 1 + n) % n, best_i]:
		var a := Vector2(_pts[i].x, _pts[i].z)
		var b := Vector2(_pts[(i + 1) % n].x, _pts[(i + 1) % n].z)
		var q := Vector2(pos.x, pos.z)
		var ab := b - a
		var t := 0.0 if ab.length_squared() == 0.0 else clampf((q - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var proj := a + ab * t
		var dist := q.distance_to(proj)
		if dist < best_dist:
			best_dist = dist
			var tan := ab.normalized()
			var right := Vector2(-tan.y, tan.x)  # tangent x UP in xz
			best = {"s": wrap_s(_cum[i] + _seg_len(i) * t), "lateral": (q - proj).dot(right), "distance": dist}
	if best["distance"] > max_dist:
		best["distance"] = INF
	return best


## min distance between points more than min_arc apart
func min_separation(min_arc := 60.0) -> float:
	var best := INF
	var n := _pts.size()
	var step := maxi(1, int(2.0 / SAMPLE_STEP))
	for i in range(0, n, step):
		var c := _cell(_pts[i])
		for dx in range(-6, 7):
			for dz in range(-6, 7):
				var k := c + Vector2i(dx, dz)
				if not _hash.has(k):
					continue
				for j in _hash[k]:
					var arc := absf(_cum[i] - _cum[j])
					arc = minf(arc, length - arc)
					if arc <= min_arc:
						continue
					best = minf(best, Vector2(_pts[i].x, _pts[i].z).distance_to(Vector2(_pts[j].x, _pts[j].z)))
	return best


func to_curve3d() -> Curve3D:
	return curve


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / HASH_CELL), floori(p.z / HASH_CELL))


func _seg_len(i: int) -> float:
	var nxt := _cum[i + 1] if i + 1 < _cum.size() else length
	return nxt - _cum[i]


func _index_at(s: float) -> int:
	var i := _cum.bsearch(s, true) - 1
	return clampi(i, 0, _pts.size() - 1)


func _tangent_i(i: int) -> Vector3:
	var n := _pts.size()
	var t := _pts[(i + 1) % n] - _pts[(i - 1 + n) % n]
	t.y = 0.0
	return t.normalized()
