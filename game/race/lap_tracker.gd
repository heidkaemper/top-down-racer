class_name LapTracker
extends RefCounted
## laps via ordered checkpoints (0 = finish); jumps skip them

const MAX_STEP := 30.0

var laps_completed := 0
var lap_started := false
var lap_start_time := 0.0
var lap_times := PackedFloat32Array()
var best_lap := INF
var wrong_way := false

var _curve: TrackCurve
var _cps: PackedFloat32Array
var _next := 0
var _last_s := -1.0
var _last_time := 0.0
var _back_time := 0.0
var _shortcuts: Array[Vector2] = []  # (s_from, s_to)


func _init(curve: TrackCurve, checkpoint_s: PackedFloat32Array, shortcuts: Array[Vector2] = []) -> void:
	_curve = curve
	_cps = checkpoint_s
	_shortcuts = shortcuts


func update(pos: Vector3, time_sec: float) -> void:
	var n := _curve.nearest(pos, 30.0)
	if n["distance"] == INF:
		return
	var s: float = n["s"]
	if _last_s < 0.0:
		_last_s = s
		_last_time = time_sec
		return
	var d := s - _last_s
	var length := _curve.length
	if d > length / 2.0:
		d -= length
	elif d < -length / 2.0:
		d += length
	var dt := time_sec - _last_time
	if d > 0.0 and (d <= MAX_STEP or _along_shortcut(_last_s, d)):
		_check_crossings(_last_s, d, time_sec)
	if dt > 0.0:
		_back_time = _back_time + dt if d / dt < -3.0 else 0.0
	wrong_way = _back_time > 0.6
	_last_s = s
	_last_time = time_sec


## jump from a shortcut start to just past its end
func _along_shortcut(s: float, d: float) -> bool:
	for sc in _shortcuts:
		var span := _curve.wrap_s(sc.y - sc.x)
		var rel := _curve.wrap_s(s - sc.x + MAX_STEP) - MAX_STEP
		if rel >= -MAX_STEP and rel <= span and rel + d <= span + MAX_STEP:
			return true
	return false


func current_lap_time(time_sec: float) -> float:
	return time_sec - lap_start_time if lap_started else 0.0


## since first start-line crossing
func race_progress() -> float:
	var start: float = _cps[0]
	if not lap_started:
		return -_curve.wrap_s(start - _last_s)
	return laps_completed * _curve.length + _curve.wrap_s(_last_s - start)


func _check_crossings(from_s: float, d: float, time_sec: float) -> void:
	var target: float = _cps[_next] if _next < _cps.size() else _cps[0]
	var ahead := _curve.wrap_s(target - from_s)
	if ahead <= 0.0 or ahead > d:
		return
	if not lap_started:
		if _next == 0:
			lap_started = true
			lap_start_time = time_sec
			_next = 1
		return
	if _next < _cps.size():
		_next += 1
		_check_crossings(from_s, d, time_sec)  # several checkpoints in one step
		return
	# lap done
	var lap := time_sec - lap_start_time
	lap_times.append(lap)
	best_lap = minf(best_lap, lap)
	laps_completed += 1
	lap_start_time = time_sec
	_next = 1
