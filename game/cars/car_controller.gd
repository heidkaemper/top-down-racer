class_name CarController
extends RigidBody3D
## Arcade car: flat physics, own grip/drift model. Front is -Z.

signal boosted(level: int)
## only the faster car of the pair emits
signal rammed(other: CarController, impact: float)

const RAM_COOLDOWN := 0.4
const SPIN_RATE := 9.0
## stun: spins first, then brakes hard, no control
const STUN_DECEL := 30.0
const STUN_SPIN_SHARE := 0.6
const SLIP_GRIP := 0.15
## speed/accel change per unit slope, capped at SLOPE_MAX
const SLOPE_EFFECT := 0.4
const SLOPE_MAX := 0.06

@export var tuning: CarTuning

var input := InputFrame.new()
## (Vector3) -> SurfaceMap.Surface; unset = asphalt
var surface_query: Callable

var _speed_scale := 1.0
var _drifting := false
var _drift_held := false
var _charge := 0.0
var _boost := 0.0
## 0..1, set by the race
var draft := 0.0
var _spin := 0.0
var _stun := 0.0
var _spin_dir := 1.0
var _slip := 0.0
var _wrecked := false
var _ram_cd := {}  # other instance id -> seconds
## frozen while touching another car, so both see pre-impact speed
var prev_velocity := Vector3.ZERO
var _touching_car := false
## (pos, dir) -> Vector2(height, rise per unit); visual only, unset = flat
var ground_query: Callable
var _ground := Vector2.ZERO
var _model_base_y := 0.0


func setup(color: Color) -> void:
	var old := get_node_or_null("Model")
	if old:
		old.free()
	var model := CarModel.build_mesh_instance(color, Color.WHITE)
	model.name = "Model"
	add_child(model)
	_model_base_y = model.position.y
	if tuning == null:
		tuning = load("res://cars/default_tuning.tres")
	contact_monitor = true
	max_contacts_reported = 6


## rad/s; understeer cap
static func max_turn_rate(speed: float, corner_grip: float, mult := 1.0) -> float:
	return corner_grip / maxf(speed, 1.0) * mult


## above the flat physics plane
func visual_height() -> float:
	return _ground.x


## radians
func visual_pitch() -> float:
	return atan(_ground.y)


func _process(_delta: float) -> void:
	if not ground_query.is_valid():
		return
	var model := get_node_or_null("Model") as Node3D
	if model:
		model.position.y = _model_base_y + _ground.x
		model.rotation.x = visual_pitch()


func forward_speed() -> float:
	return linear_velocity.dot(-global_transform.basis.z)


func is_drifting() -> bool:
	return _drifting


func drift_charge() -> float:
	return _charge


func boost_time_left() -> float:
	return _boost


## steering ignored meanwhile
func spin(duration: float) -> void:
	_spin = maxf(_spin, duration)
	_spin_dir = 1.0 if randf() < 0.5 else -1.0


func spin_time_left() -> float:
	return _spin


## applied once at the next physics step
func scale_speed(factor: float) -> void:
	_speed_scale *= factor


## spins, stops, ignores input
func stun(duration: float) -> void:
	_stun = maxf(_stun, duration)
	spin(duration * STUN_SPIN_SHARE)


func is_stunned() -> bool:
	return _stun > 0.0


## very low grip (oil)
func slip(duration: float) -> void:
	_slip = maxf(_slip, duration)


## stands still, no collision, hidden
func set_wrecked(on: bool) -> void:
	_wrecked = on
	var model := get_node_or_null("Model")
	if model:
		model.visible = not on
	for c in get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", on)
	if on:
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		_boost = 0.0
		_spin = 0.0
		_stun = 0.0
		_slip = 0.0


func slip_time_left() -> float:
	return _slip


func is_wrecked() -> bool:
	return _wrecked


## duration > 0 overrides the level's boost time
func start_boost(level: int, duration := 0.0) -> void:
	_boost = duration if duration > 0.0 else (tuning.boost_time_2 if level >= 2 else tuning.boost_time_1)
	boosted.emit(level)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var t := tuning
	if t == null:
		return
	var dt := state.step
	if _wrecked:
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		prev_velocity = Vector3.ZERO
		return
	_report_rams(state, dt)
	var basis := state.transform.basis
	var fwd := -basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := fwd.cross(Vector3.UP)
	var v := state.linear_velocity
	if _speed_scale != 1.0:
		v = Vector3(v.x * _speed_scale, v.y, v.z * _speed_scale)
		_speed_scale = 1.0
	var vf := v.dot(fwd)
	var vl := v.dot(right)
	var surf := SurfaceMap.Surface.ASPHALT
	if surface_query.is_valid():
		surf = surface_query.call(state.transform.origin)
	var boosting := _boost > 0.0
	if boosting:  # turbo ignores ground slowdown
		surf = SurfaceMap.Surface.ASPHALT
	var speed_mult: float = t.surface_speed.get(surf, 1.0)
	var grip_mult: float = t.surface_grip.get(surf, 1.0)
	if _slip > 0.0 or _spin > 0.0:
		grip_mult *= SLIP_GRIP
	var hill := 1.0
	if ground_query.is_valid():
		_ground = ground_query.call(state.transform.origin, fwd)
		hill = clampf(1.0 - SLOPE_EFFECT * _ground.y, 1.0 - SLOPE_MAX, 1.0 + SLOPE_MAX)
	var limit := t.max_speed * speed_mult * hill * (t.boost_speed_mult if boosting else 1.0) * (1.0 + t.draft_bonus * draft)

	# drift state and mini-turbo
	# held by total speed: sliding is mostly sideways
	var wants_drift := input.drift and absf(input.steer) > 0.3 and vf > 0.0 and Vector2(v.x, v.z).length() >= t.drift_min_speed
	if input.drift and wants_drift:
		_drifting = true
		_charge += dt
	elif not input.drift and _drift_held:
		if _charge >= t.boost_charge_2:
			start_boost(2)
		elif _charge >= t.boost_charge_1:
			start_boost(1)
		_charge = 0.0
		_drifting = false
	elif not wants_drift:
		_drifting = false
		_charge = 0.0
	_drift_held = input.drift

	# turn velocity to heading, keep most speed (arcade)
	var g := (t.drift_grip if _drifting else t.grip) * grip_mult
	var flat := Vector3(v.x, 0.0, v.z)
	var speed := flat.length()
	if speed > 0.01:
		var base := fwd if vf >= 0.0 else -fwd
		var ang := base.signed_angle_to(flat, Vector3.UP)
		ang *= maxf(0.0, 1.0 - g * dt)
		var keep := 1.0 - (0.05 if _drifting else 0.0) * dt - (1.0 - grip_mult) * 0.5 * dt
		var turned := base.rotated(Vector3.UP, ang) * speed * keep
		var damped := fwd * vf + right * vl * maxf(0.0, 1.0 - g * dt)
		# keep speed only when moving mostly along heading; side pushes are damped
		var w := clampf((absf(vf) / speed - 0.3) / 0.4, 0.0, 1.0)
		flat = damped.lerp(turned, w)
	vf = flat.dot(fwd)
	vl = flat.dot(right)

	# longitudinal
	if _stun > 0.0:
		_stun = maxf(0.0, _stun - dt)
		vf = move_toward(vf, 0.0, STUN_DECEL * dt)
		vl = move_toward(vl, 0.0, STUN_DECEL * dt)
	elif boosting:
		vf = minf(vf + t.boost_accel * dt, limit)
	elif input.throttle > 0.0 and vf < limit:
		vf = minf(vf + t.accel * hill * input.throttle * dt, limit)
	if _stun > 0.0:
		pass
	elif input.brake > 0.0:
		if vf > 0.5:
			vf = maxf(vf - t.brake_decel * input.brake * dt, 0.0)
		else:
			vf = maxf(vf - t.reverse_accel * input.brake * dt, -t.reverse_max)
	elif input.throttle <= 0.0 and not boosting:
		vf = move_toward(vf, 0.0, t.rolling_drag * dt)
	if vf > limit:
		vf = move_toward(vf, limit, 12.0 * dt)

	state.linear_velocity = fwd * vf + right * vl

	# relative steering
	var f := clampf(absf(vf) / t.steer_full_speed, 0.0, 1.0)
	var rate := -input.steer * t.steer_rate * f * signf(vf)
	if _drifting:
		rate *= t.drift_steer_mult
	var cap := max_turn_rate(absf(vf), t.corner_grip, t.drift_steer_mult if _drifting else 1.0)
	rate = clampf(rate, -cap, cap)
	if _spin > 0.0:
		rate = SPIN_RATE * _spin_dir
		_spin = maxf(0.0, _spin - dt)
	if _slip > 0.0:
		_slip = maxf(0.0, _slip - dt)
	state.angular_velocity = Vector3(0.0, rate, 0.0)
	if not _touching_car:
		prev_velocity = state.linear_velocity  # keep pre-impact speed while touching

	if _boost > 0.0:
		_boost = maxf(0.0, _boost - dt)


func _report_rams(state: PhysicsDirectBodyState3D, dt: float) -> void:
	for k in _ram_cd.keys():
		_ram_cd[k] -= dt
		if _ram_cd[k] <= 0.0:
			_ram_cd.erase(k)
	_touching_car = false
	for i in state.get_contact_count():
		var other = state.get_contact_collider_object(i)
		if not (other is CarController) or other == self:
			continue
		_touching_car = true
		var id: int = other.get_instance_id()
		if _ram_cd.has(id):
			continue
		var mine := prev_velocity
		var theirs: Vector3 = other.prev_velocity
		# tie: higher id reports
		if mine.length() < theirs.length() or (is_equal_approx(mine.length(), theirs.length()) and get_instance_id() < id):
			continue
		# along the centre line; first-touch normal is unreliable
		var dir: Vector3 = other.global_position - state.transform.origin
		dir.y = 0.0
		var n := dir.normalized() if dir.length() > 0.01 else state.get_contact_local_normal(i)
		var impact := absf((mine - theirs).dot(n))
		_ram_cd[id] = RAM_COOLDOWN
		other._ram_cd[get_instance_id()] = RAM_COOLDOWN  # the bounce must not report it again
		rammed.emit(other, impact)
