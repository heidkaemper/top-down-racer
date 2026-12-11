class_name ItemEffects
extends Node3D
## power-up effects; damage only reported via `damaged`

signal damaged(target: int, amount: float, spin: float, from: int)
signal slipped(target: int)
## landed on target's windscreen
signal splatted(target: int, from: int)
## hits exclude shields
signal splat_thrown(user: int, hits: int)
## once per cloud
signal smoked(target: int)

const DROP_BEHIND := 2.2
const OIL_RADIUS := 1.6
const OIL_LIFE := 10.0
## more: oldest dries up
const MAX_OIL := 6
## seconds
const OIL_DRY_TIME := 0.5
const OIL_COOLDOWN := 1.5
const OWNER_GRACE := 1.0
## × tuning.boost_time_item, leader .. last
const TURBO_FRONT := 0.8
const TURBO_BACK := 1.6
## glove: centre-to-centre reach
const GLOVE_RANGE := 6.5
const GLOVE_DAMAGE := 25.0
const GLOVE_PUSH := 13.0
## seconds of low grip after a punch
const GLOVE_SLIP := 0.6
## rocket: spawn distance ahead of the car
const ROCKET_SPAWN := 1.8
const ROCKET_RANGE := 70.0
const ROCKET_CONE := deg_to_rad(70.0)
const ROCKET_MIN_AHEAD := 1.5
## splat: paint jets from the thrower
const JETS := 12
const JET_REACH := 9.0
const JET_TIME := 0.55
const JET_START_Y := 0.35
const JET_ARC := 0.8
const SPLAT_DELAY := 0.35
## ahead first
const SPLAT_MIN_HITS := 5
## smoke wall: distance behind the car
const SMOKE_BEHIND := 4.0
const SMOKE_WIDTH := 6.0
const SMOKE_DEPTH := 3.6
const SMOKE_LIFE := 6.0
## voxel smoke cubes
const SMOKE_CUBES := 80
const FIRE_CUBES := 34
const SMOKE_RISE := 1.7
const FIRE_RISE := 0.9
const SMOKE_DARK := Color("#202127")
const SMOKE_LIGHT := Color("#5a5e69")
const FIRE_COLORS := [Color("#ff5a1f"), Color("#ff8a1f"), Color("#ffd23f")]

var _cars: Array[CarController] = []
var _healths: Array[CarHealth] = []
var _projectiles: Projectiles
var _can_hit: Callable
var _rng := RandomNumberGenerator.new()
var _jets: Array[Dictionary] = []  # {node, origin, dir, t, mat}
var _splats: Array[Dictionary] = []  # thrown, not landed: {user, t}
var _hazards: Array[Dictionary] = []  # oil: {pos, radius, life, owner, grace, node, cooldown}
var _smokes: Array[Dictionary] = []  # {pos, along, across, life, owner, node, smoke, fire, cubes, hit: {car: true}}


## optional; rocket targets must be ahead along it
var curve: TrackCurve
## paint jets; pink if unset
var colors: Array[Color] = []
## func() -> Array[int], leader first
var placing: Callable
## ground height (dunes), optional
var height_query: Callable
## optional; oil lies flat on dunes
var surface_basis: Callable
## optional: road half width at s (with curbs)
var road_half_width: Callable
## optional: func(user) -> 0 leading .. 1 last; default middle
var place_share: Callable


func _h(pos: Vector3) -> float:
	return height_query.call(pos) if height_query.is_valid() else 0.0

func setup(cars: Array[CarController], healths: Array[CarHealth], projectiles: Projectiles, can_hit: Callable) -> void:
	_cars = cars
	_healths = healths
	_projectiles = projectiles
	_can_hit = can_hit
	_rng.randomize()


func hazard_count() -> int:
	return _hazards.size()


func use(item: int, user: int) -> void:
	var car := _cars[user]
	var fwd := -car.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := fwd.cross(Vector3.UP)
	var pos := car.global_position
	match item:
		PickupField.Item.TURBO:
			var f: float = place_share.call(user) if place_share.is_valid() else 0.5
			car.start_boost(2, car.tuning.boost_time_item * lerpf(TURBO_FRONT, TURBO_BACK, f))
		PickupField.Item.OIL:
			_drop_oil(pos - fwd * DROP_BEHIND, user)
		PickupField.Item.GLOVE:
			_punch(user, pos, fwd, right)
		PickupField.Item.ROCKET:
			_projectiles.fire(Projectiles.Kind.ROCKET, user, pos + fwd * ROCKET_SPAWN + Vector3(0, 0.6, 0), fwd, Color.WHITE, rocket_target(user))
		PickupField.Item.SHIELD:
			_healths[user].shield = true
		PickupField.Item.WRENCH:
			_healths[user].repair()
		PickupField.Item.SPLAT:
			_splat(user)
		PickupField.Item.SMOKE:
			_drop_smoke(pos - fwd * SMOKE_BEHIND, fwd, user)


## nearest car ahead in ROCKET_RANGE / ROCKET_CONE, or -1 (straight)
func rocket_target(user: int) -> int:
	var car := _cars[user]
	var pos := car.global_position
	var fwd := -car.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var spawn := pos + fwd * ROCKET_SPAWN
	var su := -1.0
	if curve != null:
		su = curve.nearest(pos)["s"]
	var best := -1
	var best_d := ROCKET_RANGE
	for j in _cars.size():
		if j == user or not _can_hit.call(j):
			continue
		var rel := _cars[j].global_position - spawn
		rel.y = 0.0
		var d := rel.length()
		if d > best_d:
			continue
		if rel.dot(fwd) < ROCKET_MIN_AHEAD or fwd.angle_to(rel) > ROCKET_CONE:
			continue
		if curve != null:
			var n := curve.nearest(_cars[j].global_position)
			var gap := fposmod(float(n["s"]) - su, curve.length)
			if n["distance"] == INF or gap < 0.5 or gap > ROCKET_RANGE + 10.0:
				continue  # not ahead along the track
		best_d = d
		best = j
	return best


## paints every car ahead; shields absorb
func _splat(user: int) -> void:
	var origin := _cars[user].global_position
	var mat := StandardMaterial3D.new()
	mat.albedo_color = _color(user)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.3
	var start := _rng.randf_range(0.0, TAU)
	for k in JETS:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, start + TAU * k / JETS + _rng.randf_range(-0.15, 0.15))
		var node := _jet_node(mat)
		add_child(node)
		_jets.append({"node": node, "origin": origin, "dir": dir, "t": -_rng.randf_range(0.0, 0.06),
			"reach": JET_REACH * _rng.randf_range(0.8, 1.15), "mat": mat})
		_jet_place(_jets[-1])
	_splats.append({"user": user, "t": 0.0})


func jet_count() -> int:
	return _jets.size()


func _color(i: int) -> Color:
	return colors[i] if i < colors.size() else Color("#ff4da6")


## paint cubes plus two trailing
func _jet_node(mat: Material) -> Node3D:
	var root := Node3D.new()
	for c in [[-0.5, 0.5], [0.0, 0.46], [0.48, 0.38], [1.0, 0.24], [1.5, 0.15]]:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3.ONE * c[1]
		mi.mesh = box
		mi.material_override = mat
		mi.position = Vector3(0, 0, c[0])  # along +z, behind the head
		root.add_child(mi)
	return root


func _jet_place(j: Dictionary) -> void:
	var k := clampf(j["t"] / JET_TIME, 0.0, 1.0)
	var out := 1.0 - (1.0 - k) * (1.0 - k)  # ease out
	var origin: Vector3 = j["origin"]
	var dir: Vector3 = j["dir"]
	var p := origin + dir * (0.6 + float(j["reach"]) * out)
	p.y = _h(p) + JET_START_Y + JET_ARC * sin(PI * k)  # low arc out of the body
	var node: Node3D = j["node"]
	node.visible = j["t"] >= 0.0
	node.global_position = p
	node.global_basis = Basis.looking_at(dir, Vector3.UP).scaled(Vector3.ONE * lerpf(1.0, 0.45, k))


func _splat_step(dt: float) -> void:
	for i in range(_jets.size() - 1, -1, -1):
		var j := _jets[i]
		j["t"] += dt
		_jet_place(j)
		var mat: StandardMaterial3D = j["mat"]
		mat.albedo_color.a = clampf((1.0 - j["t"] / JET_TIME) / 0.4, 0.0, 1.0)
		if j["t"] >= JET_TIME:
			j["node"].queue_free()
			_jets.remove_at(i)
	for i in range(_splats.size() - 1, -1, -1):
		var sp := _splats[i]
		sp["t"] += dt
		if sp["t"] < SPLAT_DELAY:
			continue
		_splats.remove_at(i)
		var user: int = sp["user"]
		var hits := 0
		for t: int in splat_targets(user):
			if not _can_hit.call(t):
				continue
			if _healths[t].shield:
				_healths[t].shield = false
				continue
			hits += 1
			splatted.emit(t, user)
		splat_thrown.emit(user, hits)


## all cars ahead, topped up from behind to SPLAT_MIN_HITS
func splat_targets(user: int) -> Array[int]:
	var out: Array[int] = []
	if not placing.is_valid():
		return out
	var order: Array[int] = placing.call()
	var me := order.find(user)
	if me < 0:
		return out
	out.append_array(order.slice(0, me))
	var k := me + 1
	while out.size() < SPLAT_MIN_HITS and k < order.size():
		out.append(order[k])
		k += 1
	return out


## nearest in GLOVE_RANGE or -1
func glove_target(user: int) -> int:
	var pos := _cars[user].global_position
	var best := -1
	var best_d := GLOVE_RANGE
	for j in _cars.size():
		if j == user or not _can_hit.call(j):
			continue
		var rel := _cars[j].global_position - pos
		rel.y = 0.0
		if rel.length() <= best_d:
			best_d = rel.length()
			best = j
	return best


## knocks sideways off the puncher's line; misses punch the air
func _punch(user: int, pos: Vector3, fwd: Vector3, right: Vector3) -> void:
	var t := glove_target(user)
	var up := Vector3(0, 0.6 + _h(pos), 0)
	var aim := pos + fwd * GLOVE_RANGE * 0.6
	if t >= 0:
		var rel := _cars[t].global_position - pos
		rel.y = 0.0
		var lat := rel.dot(right)
		var side := signf(lat) if absf(lat) > 0.3 else (1.0 if _rng.randf() < 0.5 else -1.0)
		_cars[t].linear_velocity += right * side * GLOVE_PUSH
		_cars[t].slip(GLOVE_SLIP)
		damaged.emit(t, GLOVE_DAMAGE, 0.0, user)
		aim = pos + rel
	aim.y = pos.y
	var g := ItemModels.build(PickupField.Item.GLOVE)
	add_child(g)
	g.global_position = pos + up
	if (aim - pos).length() > 0.1:
		g.look_at(aim + up, Vector3.UP)
	var tw := create_tween()
	tw.tween_property(g, "global_position", aim + up, 0.12)
	tw.tween_interval(0.15)
	tw.tween_callback(g.queue_free)


func _drop_oil(pos: Vector3, owner: int) -> void:
	pos.y = 0.0
	var node := OilPuddle.build(_rng)
	add_child(node)
	node.global_position = pos + Vector3(0, _h(pos), 0)
	if surface_basis.is_valid():
		node.global_basis = surface_basis.call(pos) * node.global_basis
	OilPuddle.spread(node)
	_hazards.append({"pos": pos, "radius": OIL_RADIUS, "life": OIL_LIFE, "owner": owner,
		"grace": OWNER_GRACE, "node": node, "cooldown": {}})
	while _hazards.size() > MAX_OIL:
		_dry(_hazards.pop_front())


func _dry(h: Dictionary) -> void:
	var node: Node3D = h["node"]
	if not node.is_inside_tree():
		node.queue_free()
		return
	var tw := node.create_tween()
	tw.tween_property(node, "scale", Vector3(0.05, 1.0, 0.05), OIL_DRY_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(node.queue_free)


func smoke_count() -> int:
	return _smokes.size()


## x = centre offset, y = width; within the road
static func smoke_span(lateral: float, half: float) -> Vector2:
	var w := minf(SMOKE_WIDTH, 2.0 * half)
	var room := half - w * 0.5
	return Vector2(clampf(lateral, -room, room), w)


## across = road's right
func _drop_smoke(pos: Vector3, fwd: Vector3, owner: int) -> void:
	pos.y = 0.0
	var across := fwd.cross(Vector3.UP).normalized()
	var width := SMOKE_WIDTH
	if curve != null and road_half_width.is_valid():
		var n := curve.nearest(pos)
		if n["distance"] != INF:
			var s0: float = n["s"]
			var centre := curve.point_at(s0)
			centre.y = 0.0
			var right := curve.right_at(s0)
			right.y = 0.0
			right = right.normalized()
			var span := smoke_span((pos - centre).dot(right), road_half_width.call(s0))
			width = span.y
			pos = centre + right * span.x
			across = right
			fwd = curve.tangent_at(s0)
			fwd.y = 0.0
			fwd = fwd.normalized()
	var root := Node3D.new()
	add_child(root)
	root.global_position = pos + Vector3(0, _h(pos), 0)
	root.global_basis = Basis(across, Vector3.UP, -fwd)  # local x across, local z backwards
	var smoke := _cube_cloud(false, SMOKE_CUBES)
	var fire := _cube_cloud(true, FIRE_CUBES)
	root.add_child(smoke)
	root.add_child(fire)
	var cubes: Array[Dictionary] = []
	for k in SMOKE_CUBES + FIRE_CUBES:
		var is_fire := k >= SMOKE_CUBES
		# flames on the rim, where visible
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(0.65, 0.95) if is_fire else sqrt(_rng.randf()) * 0.95
		cubes.append({
			"x": cos(a) * r * (width - 0.6) * 0.5,
			"z": sin(a) * r * (SMOKE_DEPTH - 0.6) * 0.5,
			"dome": sqrt(1.0 - r * r) * 0.7 + 0.3,  # higher in the middle
			"phase": _rng.randf(),
			"period": _rng.randf_range(0.5, 0.8) if is_fire else _rng.randf_range(1.4, 2.3),
			"size": _rng.randf_range(0.3, 0.45) if is_fire else _rng.randf_range(0.32, 0.52),
			"drift": _rng.randf_range(-0.35, 0.35),
			"tint": _rng.randf_range(-0.06, 0.06),
			"fire": FIRE_COLORS[_rng.randi_range(0, FIRE_COLORS.size() - 1)],
		})
	_smokes.append({"pos": pos, "along": fwd, "across": across, "width": width, "life": SMOKE_LIFE, "owner": owner, "node": root,
		"smoke": smoke.multimesh, "fire": fire.multimesh, "cubes": cubes, "age": 0.0, "hit": {}})
	_place_cubes(_smokes[-1])


func _cube_cloud(fire: bool, count: int) -> MultiMeshInstance3D:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true  # colours below are sRGB
	m.roughness = 1.0
	if fire:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	box.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = box
	mm.instance_count = count
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## each cube loops up; wall grows in and sinks at the end
func _place_cubes(sm: Dictionary) -> void:
	var age: float = sm["age"]
	var whole := clampf(age / 0.35, 0.0, 1.0) * clampf(float(sm["life"]) / 0.8, 0.0, 1.0)
	var smoke: MultiMesh = sm["smoke"]
	var fire: MultiMesh = sm["fire"]
	var cubes: Array = sm["cubes"]
	for k in cubes.size():
		var c: Dictionary = cubes[k]
		var t := fposmod(age / float(c["period"]) + float(c["phase"]), 1.0)
		var size: float = c["size"] * whole
		if k < SMOKE_CUBES:
			var grow := sin(PI * minf(t * 1.25, 1.0))  # grows, then shrinks at the top
			var p := Vector3(float(c["x"]) + float(c["drift"]) * t, SMOKE_RISE * float(c["dome"]) * pow(t, 0.8) + size * 0.5, float(c["z"]))
			var sc := size * (0.6 + 0.6 * grow)
			smoke.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * sc), p))
			smoke.set_instance_color(k, SMOKE_DARK.lerp(SMOKE_LIGHT, t * 0.9 + float(c["tint"])))
		else:
			var j := k - SMOKE_CUBES
			var p := Vector3(float(c["x"]), 0.2 + FIRE_RISE * t, float(c["z"]))
			var sc := size * (1.0 - t)
			fire.set_instance_transform(j, Transform3D(Basis.from_scale(Vector3.ONE * sc), p))
			fire.set_instance_color(j, c["fire"])


func _smoke_step(dt: float) -> void:
	for i in range(_smokes.size() - 1, -1, -1):
		var sm := _smokes[i]
		sm["life"] -= dt
		sm["age"] += dt
		if sm["life"] <= 0.0:
			(sm["node"] as Node3D).queue_free()
			_smokes.remove_at(i)
			continue
		_place_cubes(sm)
		var hit: Dictionary = sm["hit"]
		var p: Vector3 = sm["pos"]
		for j in _cars.size():
			if j == sm["owner"] or hit.has(j) or not _can_hit.call(j):
				continue
			var rel := _cars[j].global_position - p
			rel.y = 0.0
			var ex := rel.dot(sm["across"]) / (float(sm["width"]) * 0.5 + 0.5)
			var ez := rel.dot(sm["along"]) / (SMOKE_DEPTH * 0.5 + 0.8)
			if ex * ex + ez * ez <= 1.0:  # inside the oval (+ ~half a car)
				hit[j] = true
				smoked.emit(j)


func _physics_process(dt: float) -> void:
	_splat_step(dt)
	_smoke_step(dt)
	for i in range(_hazards.size() - 1, -1, -1):
		var h := _hazards[i]
		h["life"] -= dt
		h["grace"] -= dt
		var cd: Dictionary = h["cooldown"]
		for k in cd.keys():
			cd[k] -= dt
			if cd[k] <= 0.0:
				cd.erase(k)
		var gone: bool = h["life"] <= 0.0
		for j in _cars.size():
			if gone:
				break
			if j == h["owner"] and h["grace"] > 0.0:
				continue
			if cd.has(j) or not _can_hit.call(j):
				continue
			var c := _cars[j].global_position
			var p: Vector3 = h["pos"]
			if Vector2(c.x - p.x, c.z - p.z).length() > h["radius"]:
				continue
			_cars[j].slip(1.2)
			_cars[j].spin(0.6)
			slipped.emit(j)
			cd[j] = OIL_COOLDOWN
		if gone:
			_hazards.remove_at(i)
			_dry(h)

