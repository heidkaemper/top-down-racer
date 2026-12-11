class_name CarFx
extends Node3D
## car visuals: damage smoke/sparks, shield ring, blink, shatter

const SHATTER_TIME := 2.0
const GRAVITY := 22.0
const FLASH_TIME := 0.15

var car: CarController
var color: Color
var _smoke: CPUParticles3D
var _sparks: CPUParticles3D
var _shield_ring: MeshInstance3D
var _danger: MeshInstance3D
var _smoke_mat: StandardMaterial3D
var _t := 0.0
var _flash := 0.0
var _flash_mat: StandardMaterial3D
var _cubes: MultiMeshInstance3D
var _cube_data: Array[Dictionary] = []  # {pos, vel, rot, spin}
var _shatter_t := -1.0
var _floor_y := 0.1  ## wreck ground height (dunes)
var _blink := 0.0


func setup(c: CarController, col: Color) -> void:
	car = c
	color = col
	_smoke = _particles(Color(0.35, 0.33, 0.36, 0.8), 0.32, 2.5, 1.0)
	_smoke.position = Vector3(0, 0.7, 1.1)
	_smoke.amount = 14
	_sparks = _particles(Color("#ffb03a"), 0.12, 6.0, 0.45)
	_sparks.position = Vector3(0, 0.7, -0.6)
	_smoke_mat = (_smoke.mesh as BoxMesh).material
	_shield_ring = _flat_ring(1.75, 2.05, Color("#7fe3ff"))
	_danger = _flat_disc(1.7, Color(1.0, 0.15, 0.1, 0.0))


func _flat_ring(inner: float, outer: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 48
	mi.mesh = t
	mi.scale = Vector3(1, 0.04, 1)
	mi.position.y = 0.18  # above dunes under the ring
	mi.material_override = _glow(col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi


func _flat_disc(radius: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = 0.02
	c.radial_segments = 32
	mi.mesh = c
	mi.position.y = 0.15
	mi.material_override = _glow(col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi


func _glow(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _particles(col: Color, size: float, speed: float, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 24
	p.lifetime = life
	p.emitting = false
	var mesh := BoxMesh.new()
	mesh.size = Vector3(size, size, size)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = m
	p.mesh = mesh
	p.direction = Vector3(0, 1, 0)
	p.spread = 35.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, 1.5 if size > 0.3 else -9.0, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	add_child(p)
	return p


## white flash on damage
func hit_flash() -> void:
	if _flash_mat == null:
		_flash_mat = StandardMaterial3D.new()
		_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash = FLASH_TIME
	_flash_mat.albedo_color = Color(1, 1, 1, 0.7)
	var model: GeometryInstance3D = car.get_node_or_null("Model")
	if model:
		model.material_overlay = _flash_mat


## per frame, from the race
func update(health: CarHealth, dt: float) -> void:
	if _flash > 0.0:
		_flash -= dt
		var model: GeometryInstance3D = car.get_node_or_null("Model")
		if _flash <= 0.0:
			if model:
				model.material_overlay = null
		else:
			_flash_mat.albedo_color.a = 0.7 * _flash / FLASH_TIME
	if _shatter_t < 0.0 and not health.is_wrecked():
		var tilt := Basis(Vector3.RIGHT, car.visual_pitch())
		global_transform = Transform3D(car.global_transform.basis.orthonormalized() * tilt, car.global_position + Vector3(0, car.visual_height(), 0))
	_t += dt
	var damage := CarHealth.MAX - health.hp
	var alive := not health.is_wrecked()
	_smoke.emitting = alive and damage >= 30.0
	_smoke_mat.albedo_color = Color(0.32, 0.3, 0.33, 0.85) if damage >= 60.0 else Color(0.88, 0.88, 0.88, 0.45)
	_sparks.emitting = alive and damage >= 75.0
	_danger.visible = alive and damage >= 75.0
	if _danger.visible:
		var m: StandardMaterial3D = _danger.material_override
		m.albedo_color.a = 0.18 + 0.3 * (0.5 + 0.5 * sin(_t * 9.0))
	# last 2 s: blink, shield running out
	var ending := health.shield_left < 2.0 and fmod(_t, 0.25) < 0.1
	_shield_ring.visible = alive and health.shield and not ending
	if _shield_ring.visible:
		var pulse := 0.5 + 0.5 * sin(_t * 6.0)
		_shield_ring.scale = Vector3.ONE * (1.0 + 0.12 * pulse)
		var sm: StandardMaterial3D = _shield_ring.material_override
		sm.albedo_color.a = 0.55 + 0.4 * pulse
	var model := car.get_node_or_null("Model")
	if model and not health.is_wrecked():
		if health.invulnerable > 0.0:
			_blink += dt
			model.visible = int(_blink * 12.0) % 2 == 0
		else:
			model.visible = true
	if _shatter_t >= 0.0:
		_animate_cubes(dt)


func lowest_cube_y() -> float:
	var lo := INF
	for c in _cube_data:
		lo = minf(lo, c["pos"].y)
	return lo


func shatter() -> void:
	var grid := CarModel.build_grid(color, Color.WHITE)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var box := BoxMesh.new()
	var v := grid.voxel_size * 2.0
	box.size = Vector3(v, v, v)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.8
	box.material = m
	mm.mesh = box
	# every 2nd voxel per axis: light but recognisable
	var picks: Array[Vector3i] = []
	for p: Vector3i in grid.cells:
		if p.x % 2 == 0 and p.y % 2 == 0 and p.z % 2 == 0:
			picks.append(p)
	mm.instance_count = picks.size()
	_cube_data.clear()
	var basis := car.global_transform.basis
	var origin := car.global_position + Vector3(0, car.visual_height(), 0)
	_floor_y = car.visual_height() + 0.1
	for k in picks.size():
		var p := picks[k]
		var local := grid.center_of(p)
		var world := origin + basis * local
		var out := Vector3(world.x - origin.x, 0.0, world.z - origin.z).normalized()
		_cube_data.append({
			"pos": world,
			"vel": out * randf_range(2.0, 7.0) + Vector3(0, randf_range(4.0, 9.0), 0),
			"rot": Vector3.ZERO,
			"spin": Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12)),
		})
		mm.set_instance_color(k, grid.cells[p])
	if _cubes:
		_cubes.queue_free()
	_cubes = MultiMeshInstance3D.new()
	_cubes.multimesh = mm
	_cubes.top_level = true
	add_child(_cubes)
	_cubes.global_transform = Transform3D.IDENTITY
	_shatter_t = 0.0
	_animate_cubes(0.0)


func _animate_cubes(dt: float) -> void:
	_shatter_t += dt
	var mm := _cubes.multimesh
	var fade := clampf((SHATTER_TIME - _shatter_t) / 0.6, 0.0, 1.0)
	for k in _cube_data.size():
		var c := _cube_data[k]
		c["vel"].y -= GRAVITY * dt
		c["pos"] += c["vel"] * dt
		if c["pos"].y < _floor_y:
			c["pos"].y = _floor_y
			c["vel"] = Vector3(c["vel"].x * 0.7, -c["vel"].y * 0.35, c["vel"].z * 0.7)
		c["rot"] += c["spin"] * dt
		var b := Basis.from_euler(c["rot"]).scaled(Vector3.ONE * fade)
		mm.set_instance_transform(k, Transform3D(b, c["pos"]))
	if _shatter_t >= SHATTER_TIME:
		_cubes.queue_free()
		_cubes = null
		_shatter_t = -1.0
