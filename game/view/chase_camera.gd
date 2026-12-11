class_name ChaseCamera
extends Camera3D
## Low camera behind the car; follows driving direction so spins don't whip the view.

const DISTANCE := 7.0
## above the focus point
const HEIGHT := 2.6
## above the road, ~roof height
const FOCUS_HEIGHT := 1.2
const LOOK_AHEAD := 4.0
const TURN_SMOOTHING := 6.0
const MIN_ABOVE_GROUND := 1.0
## speed above which it follows velocity, not nose
const VELOCITY_FOLLOW := 3.0
## jumps this large (respawn) snap
const SNAP_JUMP := 15.0
## after a spin
const RECOVER_SMOOTHING := 2.0
const RECOVER_TIME := 1.0

var target: Node3D
## (Vector3) -> ground height; unset = flat
var height_query: Callable

var _yaw := 0.0
var _last := Vector3.INF
var _recover := 0.0


func _init() -> void:
	fov = 70.0  # vertical; fits tall 2-player side-by-side views
	near = 0.1
	far = 260.0


func _ready() -> void:
	snap()


func snap() -> void:
	if target == null:
		return
	_yaw = _wanted_yaw()
	_apply()


func _process(delta: float) -> void:
	if target == null:
		return
	if _last != Vector3.INF and _last.distance_to(target.global_position) > SNAP_JUMP:
		_yaw = _wanted_yaw()
		_recover = 0.0
	elif _upset():
		_recover = RECOVER_TIME  # only the car spins, the view holds
	else:
		var k := TURN_SMOOTHING
		if _recover > 0.0:
			_recover -= delta
			k = RECOVER_SMOOTHING
		_yaw = lerp_angle(_yaw, _wanted_yaw(), 1.0 - exp(-k * delta))
	_apply()


func yaw() -> float:
	return _yaw


## spinning, sliding or stunned
func _upset() -> bool:
	if not target is CarController:
		return false
	var car := target as CarController
	return car.spin_time_left() > 0.0 or car.slip_time_left() > 0.0 or car.is_stunned()


## velocity while rolling forward, else the nose
func _wanted_yaw() -> float:
	var dir := -target.global_transform.basis.z
	if target is CarController:
		var car := target as CarController
		var v := car.linear_velocity
		v.y = 0.0
		var spinning := car.spin_time_left() > 0.0 or car.is_stunned()
		if v.length() > VELOCITY_FOLLOW and (spinning or car.forward_speed() > 0.0):
			dir = v  # deliberate reversing keeps the nose
	return atan2(-dir.x, -dir.z)


static func forward_of(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


func _apply() -> void:
	var fwd := forward_of(_yaw)
	var base := target.global_position
	_last = base
	var lift: float = target.visual_height() if target.has_method("visual_height") else 0.0
	var focus := base + Vector3(0.0, lift + FOCUS_HEIGHT, 0.0)
	var pos := focus - fwd * DISTANCE + Vector3(0.0, HEIGHT, 0.0)
	if height_query.is_valid():
		pos.y = maxf(pos.y, height_query.call(pos) + MIN_ABOVE_GROUND)
	global_position = pos
	look_at(focus + fwd * LOOK_AHEAD, Vector3.UP)
