class_name LavaMap
extends RefCounted
## Where lava lies: rivers under bridges, infield lake, cracks. Never inside the barrier except under a deck.

## lava surface y
const LEVEL := 0.0
const LAKE_RADIUS := 9.0
const WOBBLE := 0.6
## crack line half-thickness in noise units
const CRACK := 0.018
## crack distance beyond the barrier
const CRACK_CLEAR := 3.0
## river: straight across the bridge; inner end pools
const RIVER_IN := 22.0
const POOL_RADIUS := 3.5
## nearest s further away = other road part
const RIVER_REACH := 15.0

var def: TrackDef
var curve: TrackCurve
var lake := Vector3.INF
var _noise := FastNoiseLite.new()
var _cracks := FastNoiseLite.new()
var _sides := {}  # Bridge -> +1 infield right, -1 left


func _init(track_def: TrackDef, track_curve: TrackCurve) -> void:
	def = track_def
	curve = track_curve
	_noise.seed = def.seed + 1
	_noise.frequency = 0.08
	_cracks.seed = def.seed + 2
	_cracks.frequency = 0.05
	if def.world == "volcano":
		lake = TerrainBuilder.pond_spot(def, curve, Vector3.INF, 0.0, LAKE_RADIUS)
	for b in def.bridges:
		_sides[b] = _inner_side(b)


## +1: infield on the right of the road at this bridge
func _inner_side(b: Bridge) -> float:
	var c := curve.point_at(b.mid())
	var probe := c + curve.right_at(b.mid()) * 30.0
	var poly := PackedVector2Array()
	for p in def.world_points():
		poly.append(Vector2(p.x, p.z))
	return 1.0 if Geometry2D.is_point_in_polygon(Vector2(probe.x, probe.z), poly) else -1.0


## xz only
func is_lava(pos: Vector3) -> bool:
	if def.world != "volcano":
		return false
	if lake != Vector3.INF and Vector2(pos.x - lake.x, pos.z - lake.z).length() + _noise.get_noise_2d(pos.x, pos.z) * 1.5 < LAKE_RADIUS:
		return true
	var n: Dictionary = curve.nearest(pos, TerrainBuilder.BAND)
	if n["distance"] == INF:
		return false
	var s: float = n["s"]
	for b in def.bridges:
		var ds := absf(s - b.mid())
		if minf(ds, curve.length - ds) > RIVER_REACH:
			continue
		var c := curve.point_at(b.mid())
		var r := curve.right_at(b.mid())
		var rel := Vector3(pos.x - c.x, 0, pos.z - c.z)
		var along := rel.dot(r)  # > 0 = right of the road
		var across := absf(rel.dot(curve.tangent_at(b.mid())))
		var half := b.river_width * 0.5 + _noise.get_noise_2d(pos.x, pos.z) * WOBBLE
		var past: float = along * _sides[b] - RIVER_IN
		if past > 0.0:
			if Vector2(past, across).length() < POOL_RADIUS + _noise.get_noise_2d(pos.z, pos.x) * WOBBLE:
				return true
		elif across < half:
			return true
	if n["distance"] > maxf(TerrainBuilder.FLAT_UNTIL, def.barrier_offset_at(s)) + CRACK_CLEAR:
		return absf(_cracks.get_noise_2d(pos.x, pos.z)) < CRACK
	return false
