extends Node3D
## Perf test, 8 cars. Args: --phases=4,2,1 --warmup=5 --measure=15 --shots=<dir> --track=racetrack|forest|desert|volcano

const LANES := [-1.6, -0.8, 0.0, 0.8, 1.6, -1.2, 1.2, 0.4]

var _track: TrackRuntime
var _track_name := "racetrack"
var _curve: TrackCurve
var _cars: Array[Node3D] = []
var _s: Array[float] = []
var _speed: Array[float] = []
var _split: SplitScreen
var _phases: Array[int] = [4, 2, 1]
var _warmup := 5.0
var _measure := 15.0
var _shots := ""
var _phase := -1
var _t := 0.0
var _deltas: Array[float] = []
var _shot_done := false
var _report := ""
var _gpu_ms := 0.0
var _cpu_ms := 0.0
var _rids: Array[RID] = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--phases="):
			_phases.clear()
			for p in a.substr(9).split(","):
				_phases.append(int(p))
		elif a.begins_with("--warmup="):
			_warmup = float(a.substr(9))
		elif a.begins_with("--measure="):
			_measure = float(a.substr(10))
		elif a.begins_with("--shots="):
			_shots = a.substr(8)
		elif a.begins_with("--track="):
			_track_name = a.substr(8)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_track = load("res://tracks/%s.tscn" % _track_name).instantiate()
	add_child(_track)
	add_child(WorldLook.create(_track.def.world))
	_curve = _track.curve()
	for k in Race.CAR_COUNT:
		var car := Node3D.new()
		car.add_child(CarModel.build_mesh_instance(CarModel.PALETTE[k], Color.WHITE))
		add_child(car)
		_cars.append(car)
		_s.append(_track.start_s - k * 6.0)
		_speed.append(17.0 + (k % 3))
	_move_cars(0.0)
	var layer := CanvasLayer.new()
	add_child(layer)
	_split = SplitScreen.new()
	layer.add_child(_split)
	_next_phase()


func _next_phase() -> void:
	_phase += 1
	if _phase >= _phases.size():
		print(_report)
		var f := FileAccess.open("user://perf.txt", FileAccess.WRITE)
		if f:
			f.store_string(_report)
		get_tree().quit()
		return
	var n := _phases[_phase]
	var targets: Array[Node3D] = []
	for i in n:
		targets.append(_cars[i])
	_split.setup(targets, true)
	_rids = [get_viewport().get_viewport_rid()]
	for sv in _split.viewports:
		_rids.append(sv.get_viewport_rid())
	for rid in _rids:
		RenderingServer.viewport_set_measure_render_time(rid, true)
	_gpu_ms = 0.0
	_cpu_ms = 0.0
	_t = 0.0
	_deltas.clear()
	_shot_done = false


func _process(delta: float) -> void:
	_move_cars(delta)
	if _phase >= _phases.size():
		return
	_t += delta
	if _t > _warmup:
		_deltas.append(delta)
		for rid in _rids:
			_gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(rid)
			_cpu_ms += RenderingServer.viewport_get_measured_render_time_cpu(rid)
		if _shots != "" and not _shot_done and _t > _warmup + 1.0:
			_shot_done = true
			get_viewport().get_texture().get_image().save_png(_shots.path_join("perf_%dp.png" % _phases[_phase]))
	if _t > _warmup + _measure:
		_finish_phase()


func _finish_phase() -> void:
	var total := 0.0
	for d in _deltas:
		total += d
	var sorted := _deltas.duplicate()
	sorted.sort()
	var p99: float = sorted[int(sorted.size() * 0.99)] if sorted.size() > 0 else 1.0
	var nf := maxf(_deltas.size(), 1)
	var line := "PERF players=%d avg_fps=%.1f low1_fps=%.1f gpu_ms=%.2f render_cpu_ms=%.2f frames=%d" % [_phases[_phase], _deltas.size() / maxf(total, 0.001), 1.0 / p99, _gpu_ms / nf, _cpu_ms / nf, _deltas.size()]
	line += " size=%s" % str(get_viewport().get_visible_rect().size)
	print(line)
	_report += line + "\n"
	_next_phase()


func _move_cars(delta: float) -> void:
	for k in _cars.size():
		_s[k] += _speed[k] * delta
		var t := _curve.tangent_at(_s[k])
		_cars[k].global_transform = Transform3D(Basis.looking_at(t, Vector3.UP), _curve.offset_point(_s[k], LANES[k % LANES.size()]))
