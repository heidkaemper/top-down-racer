class_name TrafficCone
extends RigidBody3D
## pushable cone; returns home after RESET_TIME lying away

signal knocked(pos: Vector3)

const RESET_TIME := 12.0
const SHRINK := 0.25
const AWAY := 0.3
const STILL_SPEED := 0.3
const HOP_SPEED := 4.0
const LIE_HEIGHT := 0.36

var home: Transform3D
## (Vector3) -> float; unset = 0
var height_query: Callable
## () -> bool: car on home spot?
var home_blocked: Callable

var _knocked := false
var _still := 0.0
var _shrink := 0.0  # > 0: shrinking away
var _grow := 0.0  # > 0: growing back
var _t := 0.0
var _model: Node3D
var _lie := Basis()
var _size := 1.0


func _init() -> void:
	axis_lock_linear_y = true
	axis_lock_angular_x = true
	axis_lock_angular_z = true
	gravity_scale = 0.0
	continuous_cd = true  # kicked cone must not tunnel
	mass = 0.02
	linear_damp = 2.2
	angular_damp = 3.0
	contact_monitor = true
	max_contacts_reported = 4
	var mat := PhysicsMaterial.new()
	mat.friction = 0.0
	mat.bounce = 0.4
	physics_material_override = mat
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.42
	cyl.height = 1.2
	cs.shape = cyl
	cs.position.y = 0.6
	add_child(cs)
	_model = ObstacleModels.cone()
	add_child(_model)
	body_entered.connect(_on_body_entered)


func place(at: Transform3D) -> void:
	home = at
	global_transform = at


func knocked_over() -> bool:
	return _knocked


func _on_body_entered(body: Node) -> void:
	if body is CarController:
		if not _knocked:
			_knocked = true
			var a := randf_range(0.0, TAU)
			# on its side
			_lie = Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, PI * 0.5)
		knocked.emit(global_position)


func _physics_process(dt: float) -> void:
	_t += dt
	var speed := linear_velocity.length()
	if _shrink > 0.0:
		_shrink -= dt
		_size = maxf(_shrink / SHRINK, 0.01)
		if _shrink <= 0.0:
			_go_home()
	elif _grow > 0.0:
		_grow -= dt
		_size = clampf(1.0 - _grow / SHRINK, 0.01, 1.0)
	else:
		var away := _knocked or global_position.distance_to(home.origin) > AWAY
		if away and speed < STILL_SPEED:
			_still += dt
		else:
			_still = 0.0
		if _still >= RESET_TIME and not (home_blocked.is_valid() and home_blocked.call()):
			_still = 0.0
			_shrink = SHRINK
	# model only: height, tip, hop
	var g: float = height_query.call(global_position) if height_query.is_valid() else 0.0
	var hop := 0.25 * absf(sin(_t * 11.0)) * clampf((speed - HOP_SPEED) / 4.0, 0.0, 1.0)
	_model.position.y = g - global_position.y + hop + (LIE_HEIGHT if _knocked else 0.0)
	_model.basis = _lie.scaled(Vector3.ONE * _size)


func _go_home() -> void:
	_knocked = false
	_lie = Basis()
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, home)
	global_transform = home
	_grow = SHRINK
