class_name TrackRuntime
extends Node3D
## Root of a baked track scene with race data.

@export var def: TrackDef
@export var start_slots: Array[Transform3D] = []
@export var checkpoint_s: PackedFloat32Array
@export var start_s := 0.0

var _curve: TrackCurve
var _surfaces: SurfaceMap


func curve() -> TrackCurve:
	if _curve == null:
		_curve = TrackCurve.from_def(def)
	return _curve


func surfaces() -> SurfaceMap:
	if _surfaces == null:
		_surfaces = SurfaceMap.new(def, curve())
	return _surfaces


## for the lap trackers
func shortcut_spans() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for sc in def.shortcuts:
		out.append(Vector2(sc.s_from, sc.s_to))
	return out


## visual; 0 on flat tracks
func height_at_pos(pos: Vector3) -> float:
	if def.dunes.is_empty():
		return 0.0
	var n: Dictionary = curve().nearest(pos, def.barrier_offset() + 6.0)
	return 0.0 if n["distance"] == INF else def.height_at(n["s"])


## Vector2(road height, rise per unit along dir)
func ground_at(pos: Vector3, dir: Vector3) -> Vector2:
	if def.dunes.is_empty():
		return Vector2.ZERO
	var n: Dictionary = curve().nearest(pos, def.barrier_offset() + 6.0)
	if n["distance"] == INF:
		return Vector2.ZERO
	var s: float = n["s"]
	return Vector2(def.height_at(s), def.slope_at(s) * dir.dot(curve().tangent_at(s)))


## up = surface normal; for things lying on the road
func road_basis(pos: Vector3) -> Basis:
	if def.dunes.is_empty():
		return Basis.IDENTITY
	var n: Dictionary = curve().nearest(pos, def.barrier_offset() + 6.0)
	if n["distance"] == INF:
		return Basis.IDENTITY
	var t := curve().tangent_at(n["s"])
	var fwd := (t + Vector3.UP * def.slope_at(n["s"])).normalized()
	var right := t.cross(Vector3.UP).normalized()
	var up := right.cross(fwd).normalized()
	return Basis(right, up, -fwd)
