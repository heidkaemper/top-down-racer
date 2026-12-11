class_name Tumbleweeds
extends Node3D
## desert tumbleweeds; one wind direction per race

signal spawned(s: float)

const EVERY_MIN := 2.0
const EVERY_MAX := 4.0
const AHEAD_MIN := 30.0
const AHEAD_MAX := 50.0
const MAX := 5
const SPEED_MIN := 5.0
const SPEED_MAX := 7.0
const RADIUS := 0.7
const SLOW := 0.7
const RUN_OUT := 20.0
## outside the barrier
const BEYOND := 1.0
const HOP_HEIGHT := 0.55
const BURST_TIME := 0.5

var spawn_timer := 0.0
var wind := Vector3.RIGHT

var _obs: Obstacles
var _weeds: Array[Dictionary] = []  # {node, spin, shadow, pos, dir, speed, travelled, limit, hop, angle, seen}
var _bursts: Array[Dictionary] = []  # {node, bits: [{node, vel}], t}
var _shadow_mat: StandardMaterial3D


func setup(obs: Obstacles) -> void:
	_obs = obs
	var a := obs.rng.randf_range(0.0, TAU)
	wind = Vector3(cos(a), 0.0, sin(a))
	spawn_timer = obs.rng.randf_range(EVERY_MIN, EVERY_MAX)
	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.albedo_color = Color(0, 0, 0, 0.3)


func count() -> int:
	return _weeds.size()


func nodes_seen_by(car: int) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for w in _weeds:
		var seen: Array[bool] = w["seen"]
		if car < seen.size() and seen[car]:
			out.append(w["node"])
	return out


## start_lat = INF: from windward side
func spawn(s: float, start_lat := INF) -> void:
	var c := _obs.curve
	s = c.wrap_s(s)
	var right := c.right_at(s)
	var tan := c.tangent_at(s)
	var w_lat := wind.dot(right)
	var side := -signf(w_lat) if absf(w_lat) > 0.05 else (1.0 if _obs.rng.randf() < 0.5 else -1.0)
	var far := _obs.def.barrier_offset_at(s) + BEYOND
	var lat := side * far if start_lat == INF else start_lat
	var dir := (-side * right + tan * 0.3 * wind.dot(tan)).normalized()
	var node := Node3D.new()
	var model := ObstacleModels.tumbleweed()
	node.add_child(model)
	add_child(node)
	var shadow := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = RADIUS * 0.9
	disc.bottom_radius = RADIUS * 0.9
	disc.height = 0.02
	shadow.mesh = disc
	shadow.material_override = _shadow_mat
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	var start := c.offset_point(s, lat)
	_weeds.append({"node": node, "spin": model.get_node("Spin"), "shadow": shadow,
		"pos": Vector3(start.x, 0.0, start.z), "dir": dir,
		"speed": _obs.rng.randf_range(SPEED_MIN, SPEED_MAX), "travelled": 0.0,
		"limit": absf(lat) + far + RUN_OUT, "hop": _obs.rng.randf(), "angle": 0.0,
		"seen": _obs.roll_sight()})
	_place(_weeds[-1], 0.0)
	spawned.emit(s)


func _physics_process(dt: float) -> void:
	if _obs == null:
		return
	if _obs.active:
		spawn_timer -= dt
		if spawn_timer <= 0.0:
			spawn_timer = _obs.rng.randf_range(EVERY_MIN, EVERY_MAX)
			_try_spawn()
	for i in range(_weeds.size() - 1, -1, -1):
		var w := _weeds[i]
		w["pos"] += w["dir"] * w["speed"] * dt
		w["travelled"] += w["speed"] * dt
		_place(w, dt)
		var touched := _obs.cars_touching(w["pos"], RADIUS)
		if not touched.is_empty():
			for j in touched:
				_obs.apply_hit(j, Obstacles.Kind.TUMBLEWEED)
			_burst(w)
			_remove(i)
		elif w["travelled"] >= w["limit"]:
			_remove(i)
	_step_bursts(dt)


func _try_spawn() -> void:
	if _weeds.size() >= MAX:
		return
	var alive: Array[int] = []
	for j in _obs.car_count():
		if _obs.can_hit(j):
			alive.append(j)
	if alive.is_empty():
		return
	var car := _obs.car(alive[_obs.rng.randi_range(0, alive.size() - 1)])
	var n := _obs.curve.nearest(car.global_position, 40.0)
	if n["distance"] == INF:
		return
	var s: float = _obs.curve.wrap_s(n["s"] + _obs.rng.randf_range(AHEAD_MIN, AHEAD_MAX))
	if ObstacleSpots.is_free(_obs.def, _obs.curve, s, _obs.start_s):
		spawn(s)


func _place(w: Dictionary, dt: float) -> void:
	var p: Vector3 = w["pos"]
	var g := _obs.ground(p)
	var speed: float = w["speed"]
	w["hop"] = fmod(w["hop"] + dt * speed / 3.5, 1.0)
	var hop := HOP_HEIGHT * sin(PI * w["hop"])
	var node: Node3D = w["node"]
	node.position = Vector3(p.x, g + hop, p.z)
	w["angle"] += speed * dt / RADIUS
	var axis: Vector3 = Vector3.UP.cross(w["dir"]).normalized()
	var spin: Node3D = w["spin"]
	spin.basis = Basis(axis, -w["angle"])
	var shadow: MeshInstance3D = w["shadow"]
	shadow.position = Vector3(p.x, g + 0.03, p.z)
	shadow.scale = Vector3.ONE * (1.0 - 0.35 * hop / HOP_HEIGHT)


func _remove(i: int) -> void:
	var w := _weeds[i]
	w["node"].queue_free()
	w["shadow"].queue_free()
	_weeds.remove_at(i)


## twig puff
func _burst(w: Dictionary) -> void:
	var root := Node3D.new()
	add_child(root)
	root.position = w["node"].position + Vector3(0, RADIUS, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = ObstacleModels.TWIG
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var bits: Array = []
	for k in 12:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.08, 0.08, _obs.rng.randf_range(0.2, 0.4))
		mi.mesh = box
		mi.material_override = mat
		root.add_child(mi)
		var a := _obs.rng.randf_range(0.0, TAU)
		var v := Vector3(cos(a), _obs.rng.randf_range(0.4, 1.2), sin(a)) * _obs.rng.randf_range(3.0, 6.0)
		mi.rotation = Vector3(_obs.rng.randf() * TAU, _obs.rng.randf() * TAU, 0)
		bits.append({"node": mi, "vel": v})
	_bursts.append({"node": root, "bits": bits, "t": 0.0, "mat": mat})


func _step_bursts(dt: float) -> void:
	for i in range(_bursts.size() - 1, -1, -1):
		var b := _bursts[i]
		b["t"] += dt
		for bit in b["bits"]:
			bit["vel"].y -= 12.0 * dt
			bit["node"].position += bit["vel"] * dt
			bit["node"].rotate_x(9.0 * dt)
		b["mat"].albedo_color.a = clampf(1.0 - b["t"] / BURST_TIME, 0.0, 1.0)
		if b["t"] >= BURST_TIME:
			b["node"].queue_free()
			_bursts.remove_at(i)
