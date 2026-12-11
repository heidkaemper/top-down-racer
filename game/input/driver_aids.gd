class_name DriverAids
extends RefCounted
## Shapes a human's raw steering: speed curve, build-up, key ramp, edge assist.

const SATURATION := 0.9
const EXPO_SLOW := 1.2
const EXPO_FAST := 2.3
## stick share for normal bends / lock it reaches there
const TURN_ZONE := 0.95
const NORMAL_GAIN := 0.6
## build-up time constant, gamepad
const BUILD_UP := 0.1
## seconds straight to full lock, keys
const KEY_RAMP := 0.25
const KEY_NORMAL := 0.6
const KEY_FULL_AFTER := 0.5
## edge assist: starts this far inside the road edge, full after ASSIST_RAMP more
const ASSIST_MARGIN := 1.0
const ASSIST_RAMP := 1.5
const ASSIST_MAX := 0.7
const ASSIST_LOOK := 6.0

var settings: PlayerSettings
var is_keyboard := false
var _steer := 0.0
var _key_held := 0.0


func _init(player_settings: PlayerSettings, keyboard := false) -> void:
	settings = player_settings
	is_keyboard = keyboard


## changes f.steer in place
func apply(f: InputFrame, car: CarController, curve: TrackCurve, def: TrackDef, dt: float) -> void:
	var target := _key_target(f.steer, dt) if is_keyboard else shape(f.steer, _speed_share(car))
	if settings.assist and curve != null and def != null:
		target = _assist(target, car, curve, def)
	if signf(target) != signf(_steer):
		_steer = 0.0  # side change starts from straight
	if absf(target) <= absf(_steer):
		_steer = target  # letting go is immediate
	elif is_keyboard:
		_steer = move_toward(_steer, target, dt / KEY_RAMP)
	else:
		_steer = lerpf(_steer, target, 1.0 - exp(-dt / BUILD_UP))
	f.steer = _steer


## speed_share 0 (standing) .. 1 (top speed)
static func shape(x: float, speed_share: float, zone := TURN_ZONE) -> float:
	var s := minf(absf(x) / SATURATION, 1.0)
	var p := lerpf(EXPO_SLOW, EXPO_FAST, clampf(speed_share, 0.0, 1.0))
	if s <= zone:
		return signf(x) * NORMAL_GAIN * pow(s, p)
	var edge := NORMAL_GAIN * pow(zone, p)
	return signf(x) * lerpf(edge, 1.0, (s - zone) / (1.0 - zone))


## normal bend first, full lock when held
func _key_target(x: float, dt: float) -> float:
	if x == 0.0 or signf(x) != signf(_steer) and _steer != 0.0:
		_key_held = 0.0
	if x == 0.0:
		return 0.0
	_key_held += dt
	return signf(x) * (1.0 if _key_held > KEY_FULL_AFTER else KEY_NORMAL)


static func _speed_share(car: CarController) -> float:
	if car.tuning == null or car.tuning.max_speed <= 0.0:
		return 1.0
	return absf(car.forward_speed()) / car.tuning.max_speed


func _assist(target: float, car: CarController, curve: TrackCurve, def: TrackDef) -> float:
	var pos := car.global_position
	var n := curve.nearest(pos, 40.0)
	if n["distance"] == INF:
		return target
	var s: float = n["s"]
	var lat: float = n["lateral"]
	var hw := def.half_width_at(s)
	var over := absf(lat) - (hw - ASSIST_MARGIN)
	if over <= 0.0:
		return target
	var outward := curve.right_at(s) * signf(lat)
	if car.linear_velocity.dot(outward) <= 0.0:
		return target  # already heading back
	var w := clampf(over / ASSIST_RAMP, 0.0, 1.0) * ASSIST_MAX
	var aim := curve.offset_point(s + ASSIST_LOOK, clampf(lat, -(hw - 1.0), hw - 1.0))
	var to := aim - pos
	to.y = 0.0
	var a := clampf(-_forward(car).signed_angle_to(to, Vector3.UP) * 2.5, -1.0, 1.0)
	if signf(target) == signf(a) and absf(target) >= absf(a):
		return target  # player already steers back harder
	return lerpf(target, a, w)


static func _forward(car: CarController) -> Vector3:
	var fwd := -car.global_transform.basis.z
	fwd.y = 0.0
	return fwd.normalized()
