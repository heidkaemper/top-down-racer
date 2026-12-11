class_name BoarCrossing
extends Node3D
## boar crossing at s: sow + piglets cross; touching car spins

enum Phase { WAIT, WARN, CROSS }

const WAIT_MIN := 6.0
const WAIT_MAX := 14.0
## first crossing comes sooner
const FIRST_WAIT_MAX := 8.0
const WARN_TIME := 1.2
const SPEED := 3.5
const RUN_SPEED := 6.0
## clear space between pigs
const GAP := 1.2
const SOW_RADIUS := 1.0
const PIGLET_RADIUS := 0.7
const SOW_LENGTH := 2.2
const PIGLET_LENGTH := 1.3
const TUMBLE := 0.4
## behind the barriers
const BEYOND := 1.5
const MAX_PIGLETS := 3
const HOP := 0.45
const SIGN_TILT := deg_to_rad(40.0)

var phase := Phase.WAIT
var wait_left := 0.0
var s := 0.0
## +1 from right (positive lateral), -1 from left
var side := 1.0

var _obs: Obstacles
var _far := 0.0  # barrier offset
var _warn_left := 0.0
var _size := 3  # sow + piglets
var _pigs: Array[Node3D] = []
var _along: Array[float] = []  # from start point
var _speed: Array[float] = []
var _tumble: Array[float] = []
var _hit_cars := {}
var _seen: Array[bool] = []
var _bushes: Array[Node3D] = []
var _t := 0.0


func setup(obs: Obstacles, at_s: float) -> void:
	_obs = obs
	s = at_s
	_far = obs.def.barrier_offset_at(s)
	wait_left = obs.rng.randf_range(2.0, FIRST_WAIT_MAX)
	var c := obs.curve
	var tan := c.tangent_at(s)
	for k in [-1.0, 1.0]:
		var b := ObstacleModels.bush()
		add_child(b)
		var p := c.offset_point(s, k * (_far + 1.9))
		b.position = Vector3(p.x, obs.ground(p), p.z)
		b.scale = Vector3.ONE * 1.8
		_bushes.append(b)
	var sign_model := ObstacleModels.deer_sign()
	add_child(sign_model)
	var sp := c.offset_point(c.wrap_s(s - 9.0), _far - 0.3)
	sign_model.position = Vector3(sp.x, obs.ground(sp), sp.z)
	# tilted back for the top-down camera
	sign_model.basis = Basis.looking_at(tan, Vector3.UP) * Basis(Vector3.RIGHT, -SIGN_TILT)
	for i in MAX_PIGLETS + 1:
		var pivot := Node3D.new()
		var model := ObstacleModels.boar(i > 0)
		model.name = "Model"
		pivot.add_child(model)
		pivot.add_to_group("boar")
		pivot.set_meta("radius", SOW_RADIUS if i == 0 else PIGLET_RADIUS)
		pivot.visible = false
		add_child(pivot)
		_pigs.append(pivot)
		_along.append(0.0)
		_speed.append(SPEED)
		_tumble.append(0.0)


func herd_size() -> int:
	return _size


## 0 = the sow
func pig_lateral(i: int) -> float:
	return side * (_far + BEYOND) - side * _along[i]


func visible_pigs() -> Array[Node3D]:
	var out: Array[Node3D] = []
	if phase != Phase.CROSS:
		return out
	for i in _size:
		if _pigs[i].visible:
			out.append(_pigs[i])
	return out


func seen_by(car: int) -> bool:
	return phase == Phase.CROSS and car < _seen.size() and _seen[car]


func _physics_process(dt: float) -> void:
	_t += dt
	match phase:
		Phase.WAIT:
			if _obs.active:
				wait_left -= dt
				if wait_left <= 0.0:
					_start_warning()
		Phase.WARN:
			_warn_left -= dt
			_shake(dt)
			if _warn_left <= 0.0:
				_start_crossing()
		Phase.CROSS:
			_step_herd(dt)


func _start_warning() -> void:
	phase = Phase.WARN
	_warn_left = WARN_TIME
	side = 1.0 if _obs.rng.randf() < 0.5 else -1.0
	_size = 1 + _obs.rng.randi_range(2, MAX_PIGLETS)
	_obs.warned.emit(_bushes[0 if side < 0.0 else 1].global_position)


func _start_crossing() -> void:
	phase = Phase.CROSS
	_hit_cars.clear()
	_seen = _obs.roll_sight()
	for b in _bushes:
		b.rotation = Vector3.ZERO
	var back := 0.0
	for i in _pigs.size():
		var length := SOW_LENGTH if i == 0 else PIGLET_LENGTH
		if i > 0:
			back += GAP + length * 0.5
		_along[i] = -back
		back += length * 0.5
		_speed[i] = SPEED
		_tumble[i] = 0.0
		_pigs[i].visible = false


func _shake(_dt: float) -> void:
	var b := _bushes[0 if side < 0.0 else 1]
	b.rotation.z = sin(_t * 32.0) * 0.14
	b.rotation.x = cos(_t * 27.0) * 0.08


func _step_herd(dt: float) -> void:
	var total := 2.0 * (_far + BEYOND)
	var all_out := true
	var dir := _obs.curve.right_at(s) * -side
	for i in _size:
		_along[i] += _speed[i] * dt
		_tumble[i] = maxf(0.0, _tumble[i] - dt)
		var pig := _pigs[i]
		pig.visible = _along[i] >= 0.0 and _along[i] <= total
		if _along[i] < total:
			all_out = false
		if not pig.visible:
			continue
		var lat := pig_lateral(i)
		var p := _obs.curve.offset_point(s, lat)
		var y := _obs.ground(p)
		# barrier hop, trot bob, tumble
		var hop := HOP * maxf(0.0, 1.0 - absf(absf(lat) - _far) / 0.7)
		var bob := 0.05 * absf(sin(_t * 14.0 + i))
		var k := 1.0 - _tumble[i] / TUMBLE if _tumble[i] > 0.0 else 0.0
		var lift := 0.5 * sin(PI * k) if _tumble[i] > 0.0 else 0.0
		pig.position = Vector3(p.x, y + hop + bob + lift, p.z)
		pig.basis = Basis.looking_at(dir, Vector3.UP)
		var model: Node3D = pig.get_node("Model")
		model.rotation.z = TAU * k if _tumble[i] > 0.0 else 0.0
		for j in _obs.cars_touching(pig.position, pig.get_meta("radius")):
			if _hit_cars.has(j):
				continue
			_hit_cars[j] = true
			_obs.apply_hit(j, Obstacles.Kind.BOAR)
			_tumble[i] = TUMBLE
			_speed[i] = RUN_SPEED
	if all_out:
		phase = Phase.WAIT
		wait_left = _obs.rng.randf_range(WAIT_MIN, WAIT_MAX)
		for pig in _pigs:
			pig.visible = false
