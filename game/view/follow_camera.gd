class_name FollowCamera
extends Camera3D
## Top-down follow camera, north up, looks ahead.

@export var elevation_deg := 75.0
@export var distance := 75.0
@export var look_ahead := 4.0
@export var smoothing := 3.0

var target: Node3D
var _focus := Vector3.ZERO


static func compute_position(focus: Vector3, elev_deg: float, dist: float) -> Vector3:
	var e := deg_to_rad(elev_deg)
	return focus + Vector3(0.0, dist * sin(e), dist * cos(e))


func _ready() -> void:
	fov = 26.0
	near = 5.0
	far = 400.0
	snap()


func snap() -> void:
	if target != null:
		_focus = _wanted_focus()
	_apply()


func _process(delta: float) -> void:
	if target == null:
		return
	_focus = _focus.lerp(_wanted_focus(), 1.0 - exp(-smoothing * delta))
	_apply()


func _wanted_focus() -> Vector3:
	var fwd := -target.global_transform.basis.z
	fwd.y = 0.0
	var f := target.global_position
	f.y = 0.0
	return f + fwd.normalized() * look_ahead


func _apply() -> void:
	global_position = compute_position(_focus, elevation_deg, distance)
	look_at(_focus, Vector3.UP)
