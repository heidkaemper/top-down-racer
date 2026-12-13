class_name LavaRocks
extends Node3D
## volcano: rocks fall ahead of cars, warned by a glowing shadow; hit only after landing

signal spawned(s: float)
signal landed(pos: Vector3)

const EVERY_MIN := 3.0
const EVERY_MAX := 5.0
const AHEAD_MIN := 30.0
const AHEAD_MAX := 50.0
const MAX := 4
const WARN_TIME := 1.0
const DROP_HEIGHT := 6.0
const RADIUS := 0.6
const SLOW := 0.5
const ROLL_TIME := 1.5
const ROLL_SPEED := 1.2
const CRUMBLE_TIME := 0.5
## lateral spread on the road, fraction of half width
const SPREAD := 0.7

var spawn_timer := 0.0

var _obs: Obstacles
var _rocks: Array[Dictionary] = []  # {node, spin, shadow, pos, dir, t, warn, seen}
var _bursts: Array[Dictionary] = []  # {node, bits: [{node, vel}], t, mat}
var _shadow_mat: StandardMaterial3D


func setup(obs: Obstacles) -> void:
	_obs = obs
	spawn_timer = obs.rng.randf_range(EVERY_MIN, EVERY_MAX)
	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.albedo_color = Color(1.0, 0.35, 0.05, 0.45)


func count() -> int:
	return _rocks.size()


func nodes_seen_by(car: int) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for r in _rocks:
		var seen: Array[bool] = r["seen"]
		if car < seen.size() and seen[car]:
			out.append(r["shadow"])
	return out


## lateral = INF: random on the road; warn = fall time
func spawn(s: float, lateral := INF, warn := WARN_TIME) -> void:
	var c := _obs.curve
	s = c.wrap_s(s)
	var hw := _obs.def.half_width_at(s)
	var lat := _obs.rng.randf_range(-hw, hw) * SPREAD if lateral == INF else lateral
	var p := c.offset_point(s, lat)
	var node := Node3D.new()
	var model := ObstacleModels.lava_rock()
	node.add_child(model)
	add_child(node)
	var shadow := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = RADIUS
	disc.bottom_radius = RADIUS
	disc.height = 0.02
	shadow.mesh = disc
	shadow.material_override = _shadow_mat
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	var a := _obs.rng.randf_range(0.0, TAU)
	_rocks.append({"node": node, "spin": model.get_node("Spin"), "shadow": shadow,
		"pos": Vector3(p.x, 0.0, p.z), "dir": Vector3(cos(a), 0.0, sin(a)), "t": 0.0, "warn": warn,
		"seen": _obs.roll_sight()})
	_place(_rocks[-1])
	spawned.emit(s)


func _physics_process(dt: float) -> void:
	if _obs == null:
		return
	if _obs.active:
		spawn_timer -= dt
		if spawn_timer <= 0.0:
			spawn_timer = _obs.rng.randf_range(EVERY_MIN, EVERY_MAX)
			_try_spawn()
	for i in range(_rocks.size() - 1, -1, -1):
		var r := _rocks[i]
		var was_falling: bool = r["t"] < r["warn"]
		r["t"] += dt
		if r["t"] >= r["warn"]:
			if was_falling:
				landed.emit(r["pos"])
			r["pos"] += r["dir"] * ROLL_SPEED * dt
		_place(r)
		if r["t"] < r["warn"]:
			continue
		var touched := _obs.cars_touching(r["pos"], RADIUS)
		if not touched.is_empty():
			for j in touched:
				_obs.apply_hit(j, Obstacles.Kind.LAVA_ROCK)
			_crumble(r)
			_remove(i)
		elif r["t"] >= r["warn"] + ROLL_TIME:
			_crumble(r)
			_remove(i)
	_step_bursts(dt)


func _try_spawn() -> void:
	if _rocks.size() >= MAX:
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


func _place(r: Dictionary) -> void:
	var p: Vector3 = r["pos"]
	var g := _obs.ground(p)
	var warn: float = r["warn"]
	var k := 1.0 if warn <= 0.0 else clampf(r["t"] / warn, 0.0, 1.0)
	var node: Node3D = r["node"]
	node.position = Vector3(p.x, g + DROP_HEIGHT * (1.0 - k * k), p.z)
	var spin: Node3D = r["spin"]
	var rolled := maxf(0.0, r["t"] - warn) * ROLL_SPEED / RADIUS
	spin.basis = Basis(Vector3.UP.cross(r["dir"]).normalized(), -rolled)
	var shadow: MeshInstance3D = r["shadow"]
	var top := g
	for i in 8:  # rim on slopes
		var a := i * TAU / 8.0
		top = maxf(top, _obs.ground(p + Vector3(cos(a), 0, sin(a)) * RADIUS))
	shadow.position = Vector3(p.x, top + 0.03, p.z)
	shadow.scale = Vector3.ONE * (0.4 + 0.6 * k)


func _remove(i: int) -> void:
	var r := _rocks[i]
	r["node"].queue_free()
	r["shadow"].queue_free()
	_rocks.remove_at(i)


## glowing bits
func _crumble(r: Dictionary) -> void:
	var root := Node3D.new()
	add_child(root)
	root.position = r["node"].position + Vector3(0, RADIUS, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = ObstacleModels.ROCK
	mat.emission_enabled = true
	mat.emission = ObstacleModels.ROCK_GLOW
	mat.emission_energy_multiplier = 0.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var bits: Array = []
	for k in 10:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3.ONE * _obs.rng.randf_range(0.12, 0.24)
		mi.mesh = box
		mi.material_override = mat
		root.add_child(mi)
		var a := _obs.rng.randf_range(0.0, TAU)
		var v := Vector3(cos(a), _obs.rng.randf_range(0.6, 1.4), sin(a)) * _obs.rng.randf_range(2.5, 5.0)
		bits.append({"node": mi, "vel": v})
	_bursts.append({"node": root, "bits": bits, "t": 0.0, "mat": mat})


func _step_bursts(dt: float) -> void:
	for i in range(_bursts.size() - 1, -1, -1):
		var b := _bursts[i]
		b["t"] += dt
		for bit in b["bits"]:
			bit["vel"].y -= 12.0 * dt
			bit["node"].position += bit["vel"] * dt
			bit["node"].rotate_x(8.0 * dt)
		b["mat"].albedo_color.a = clampf(1.0 - b["t"] / CRUMBLE_TIME, 0.0, 1.0)
		if b["t"] >= CRUMBLE_TIME:
			b["node"].queue_free()
			_bursts.remove_at(i)
