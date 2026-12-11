class_name Projectiles
extends Node3D
## paint balls and homing rockets; reports hits

enum Kind { PAINT, ROCKET }

signal hit(target: int, kind: int, from: int)
## target: rocket's target or -1
signal fired(kind: int, from: int, target: int)

const PAINT_SPEED := 32.0
const PAINT_RANGE := 35.0
const ROCKET_SPEED := 40.0
const ROCKET_LIFE := 3.0
const ROCKET_TURN := 3.2  ## rad/s, minimum
## near target: turn rate to reach it on a circle, times this
const ROCKET_TIGHTEN := 1.5
const HIT_RADIUS := 1.3

var _cars: Array[CarController] = []
var _can_hit: Callable
var _curve: TrackCurve
var _barrier: Callable  ## s -> barrier distance from centre
## ground height (dunes), optional
var height_query: Callable
var _shots: Array[Dictionary] = []
var _paint_mesh := BoxMesh.new()  # voxel look
var _paint_mats := {}
var _puff_mesh := BoxMesh.new()


func _init() -> void:
	_paint_mesh.size = Vector3(0.36, 0.36, 0.36)
	_puff_mesh.size = Vector3(0.16, 0.16, 0.16)


## can_hit(i) filters wrecked / invulnerable
func setup(cars: Array[CarController], can_hit: Callable, curve: TrackCurve, barrier: Callable) -> void:
	_cars = cars
	_can_hit = can_hit
	_curve = curve
	_barrier = barrier


func _h(pos: Vector3) -> float:
	return height_query.call(pos) if height_query.is_valid() else 0.0


func shot_count() -> int:
	return _shots.size()


func _beyond_barrier(pos: Vector3) -> bool:
	var n: Dictionary = _curve.nearest(pos, 20.0)
	return n["distance"] == INF or n["distance"] > _barrier.call(n["s"])


## target: homing car, -1 = straight
func fire(kind: Kind, from: int, pos: Vector3, dir: Vector3, color: Color, target := -1) -> void:
	dir.y = 0.0
	dir = dir.normalized()
	var node: Node3D
	if kind == Kind.PAINT:
		var mi := MeshInstance3D.new()
		mi.mesh = _paint_mesh
		mi.material_override = _paint_material(color)
		node = mi
	else:
		node = _rocket_node()
		node.look_at_from_position(pos, pos + dir, Vector3.UP)
	add_child(node)
	node.global_position = pos
	if kind == Kind.PAINT:
		node.global_basis = Basis.looking_at(dir, Vector3.UP)
	var speed := PAINT_SPEED if kind == Kind.PAINT else ROCKET_SPEED
	var life := PAINT_RANGE / PAINT_SPEED if kind == Kind.PAINT else ROCKET_LIFE
	_shots.append({"kind": kind, "from": from, "pos": pos, "vel": dir * speed, "life": life, "node": node, "color": color, "target": target})
	fired.emit(kind, from, target)


func _physics_process(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for s in _shots:
		_home(s, dt)
		s["pos"] += s["vel"] * dt
		s["life"] -= dt
		var node: Node3D = s["node"]
		node.global_position = s["pos"] + Vector3(0, _h(s["pos"]), 0)
		var done: bool = s["life"] <= 0.0
		var target: int = _hit_test(s)
		if target >= 0:
			hit.emit(target, s["kind"], s["from"])
			done = true
		elif _curve != null and _beyond_barrier(s["pos"]):
			done = true
		if done:
			if s["kind"] == Kind.PAINT:
				_puff(s["pos"] + Vector3(0, _h(s["pos"]), 0), s["color"])
			node.queue_free()
		else:
			keep.append(s)
	_shots = keep


func _home(s: Dictionary, dt: float) -> void:
	var t: int = s["target"]
	if t < 0 or t >= _cars.size() or (_can_hit.is_valid() and not _can_hit.call(t)):
		return
	var vel: Vector3 = s["vel"]
	var to: Vector3 = _cars[t].global_position - s["pos"]
	to.y = 0.0
	if to.length() < 0.01:
		return
	var ang := vel.signed_angle_to(to, Vector3.UP)
	if absf(ang) > PI / 2.0:  # flew past: never loop back
		s["target"] = -1
		return
	var rate := maxf(ROCKET_TURN, ROCKET_TIGHTEN * 2.0 * vel.length() * absf(sin(ang)) / to.length())
	var turn := clampf(ang, -rate * dt, rate * dt)
	s["vel"] = vel.rotated(Vector3.UP, turn)
	var node: Node3D = s["node"]
	node.look_at(node.global_position + s["vel"], Vector3.UP)


func _hit_test(s: Dictionary) -> int:
	var p: Vector3 = s["pos"]
	for i in _cars.size():
		if i == s["from"]:
			continue
		if _can_hit.is_valid() and not _can_hit.call(i):
			continue
		var c := _cars[i].global_position
		if Vector2(p.x - c.x, p.z - c.z).length() < HIT_RADIUS:
			return i
	return -1


func _puff(pos: Vector3, color: Color) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 10
	p.lifetime = 0.45
	p.explosiveness = 1.0
	p.mesh = _puff_mesh
	p.material_override = _unshaded(color)
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -14, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(0.6).timeout.connect(p.queue_free)


## shared per colour
func _paint_material(color: Color) -> StandardMaterial3D:
	if not _paint_mats.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 0.6
		m.roughness = 0.4
		_paint_mats[color] = m
	return _paint_mats[color]


func _unshaded(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _rocket_node() -> Node3D:
	return ItemModels.build(PickupField.Item.ROCKET)
