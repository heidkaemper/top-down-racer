class_name RacingLine
extends RefCounted
## bot line: lateral offset and target speed along s

const STEP := 2.0
const LAT_ACCEL := 28.0
const BRAKE := 30.0
const ITERATIONS := 200

var length := 0.0
var max_lateral := 0.0
var _max_lat := PackedFloat32Array()
var _curve: TrackCurve
var _lat := PackedFloat32Array()
var _speed := PackedFloat32Array()


## lat_accel: units/s²
static func build(curve: TrackCurve, def: TrackDef, max_speed: float, lat_accel := LAT_ACCEL) -> RacingLine:
	var rl := RacingLine.new()
	rl._curve = curve
	rl.length = curve.length
	rl.max_lateral = def.half_width - 1.2
	var n := int(curve.length / STEP)
	rl._max_lat.resize(n)
	for i in n:
		rl._max_lat[i] = def.half_width_at(i * STEP) - 1.2
	var centre := PackedVector3Array()
	var right := PackedVector3Array()
	for i in n:
		centre.append(curve.point_at(i * STEP))
		right.append(curve.right_at(i * STEP))
	var lat := PackedFloat32Array()
	lat.resize(n)
	lat.fill(0.0)
	# relax towards neighbours' midpoint (world space)
	for it in ITERATIONS:
		var nxt := lat.duplicate()
		for i in n:
			var a := centre[(i - 1 + n) % n] + right[(i - 1 + n) % n] * lat[(i - 1 + n) % n]
			var b := centre[(i + 1) % n] + right[(i + 1) % n] * lat[(i + 1) % n]
			var want := ((a + b) * 0.5 - centre[i]).dot(right[i])
			nxt[i] = clampf(lerpf(lat[i], want, 0.5), -rl._max_lat[i], rl._max_lat[i])
		lat = nxt
	rl._lat = lat
	# speed from curve radius
	var pts := PackedVector3Array()
	for i in n:
		pts.append(centre[i] + right[i] * lat[i])
	var sp := PackedFloat32Array()
	sp.resize(n)
	var k := 3
	for i in n:
		var r := _radius(pts[(i - k + n) % n], pts[i], pts[(i + k) % n])
		sp[i] = minf(max_speed, sqrt(lat_accel * r))
	for pass_i in 2:
		for j in n:
			var i := n - 1 - j
			sp[i] = minf(sp[i], sqrt(sp[(i + 1) % n] * sp[(i + 1) % n] + 2.0 * BRAKE * STEP))
	rl._speed = sp
	return rl


## half usable road width minus margin
func max_lateral_at(s: float) -> float:
	return _sample(_max_lat, s)


func lateral_at(s: float) -> float:
	return _sample(_lat, s)


func point_at(s: float) -> Vector3:
	return _curve.offset_point(s, lateral_at(s))


func speed_at(s: float) -> float:
	return _sample(_speed, s)


func _sample(arr: PackedFloat32Array, s: float) -> float:
	var n := arr.size()
	var x := fposmod(s, length) / STEP
	var i := int(x) % n
	return lerpf(arr[i], arr[(i + 1) % n], x - floorf(x))


static func _radius(a: Vector3, b: Vector3, c: Vector3) -> float:
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var bc := Vector2(c.x - b.x, c.z - b.z)
	var ca := Vector2(a.x - c.x, a.z - c.z)
	var cross := absf(ab.x * bc.y - ab.y * bc.x)
	if cross < 0.0001:
		return 100000.0
	return ab.length() * bc.length() * ca.length() / (2.0 * cross)
