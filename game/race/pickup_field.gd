class_name PickupField
extends Node3D
## road pick-ups: "?" boxes, paint buckets, wrenches

enum Item { TURBO, OIL, GLOVE, ROCKET, SHIELD, WRENCH, AMMO, BOX, SPLAT, SMOKE, TRIPLE }

const BOXES := 8
const BUCKETS := 3
const WRENCHES := 2
const RESPAWN := 4.0
const RADIUS := 1.8
const MIN_GAP := 8.0
const START_CLEAR := 20.0
const MODEL_SCALE := 1.15
const MODEL_HEIGHT := 0.5
const WRENCH_RESPAWN := 1.5

var _curve: TrackCurve
var _def: TrackDef
var _start_s := 0.0
var _rng := RandomNumberGenerator.new()
var _active: Array[Dictionary] = []  # {pos, item, node}
var _pending: Array[Dictionary] = []  # {t, item, pos}; item -1 = random new one
var _t := 0.0


func setup(curve: TrackCurve, def: TrackDef, seed: int, start_s: float) -> void:
	_curve = curve
	_def = def
	_start_s = start_s
	_rng.seed = seed
	for k in BOXES:
		_spawn(Item.BOX)
	for k in BUCKETS:
		_spawn(Item.AMMO)
	for k in WRENCHES:
		_spawn(Item.WRENCH)


func active_count() -> int:
	return _active.size()


func positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for a in _active:
		out.append(a["pos"])
	return out


func positions_of(item: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for a in _active:
		if a["item"] == item:
			out.append(a["pos"])
	return out


## Item.BOX/AMMO/WRENCH or -1
func try_collect(pos: Vector3, has_item: bool, damaged := false, ammo_full := true) -> int:
	for i in _active.size():
		var p: Vector3 = _active[i]["pos"]
		if Vector2(p.x - pos.x, p.z - pos.z).length() > RADIUS:
			continue
		var item: int = _active[i]["item"]
		match item:
			Item.WRENCH:
				if not damaged:
					continue
				_pending.append({"t": WRENCH_RESPAWN, "item": item, "pos": p})
			Item.AMMO:
				if ammo_full:
					continue
				_pending.append({"t": RESPAWN, "item": item, "pos": Vector3.INF})
			_:
				if has_item:
					continue
				_pending.append({"t": RESPAWN, "item": item, "pos": Vector3.INF})
		_active[i]["node"].queue_free()
		_active.remove_at(i)
		return item
	return -1


func _physics_process(dt: float) -> void:
	for i in range(_pending.size() - 1, -1, -1):
		_pending[i]["t"] -= dt
		if _pending[i]["t"] <= 0.0:
			var pend: Dictionary = _pending[i]
			_pending.remove_at(i)
			if pend["pos"] != Vector3.INF:
				debug_place(pend["item"], pend["pos"])
			else:
				_spawn(pend["item"])


func _process(dt: float) -> void:
	_t += dt
	for a in _active:
		var model: Node3D = a["node"].get_node("Model")
		model.rotation.y = _t * 1.6
		model.position.y = MODEL_HEIGHT + sin(_t * 3.0 + a["pos"].x) * 0.1


func _spawn(item: int) -> void:
	for attempt in 60:
		var s := _rng.randf() * _curve.length
		var lat_max := _def.half_width_at(s) - 1.0
		if _curve.wrap_s(_start_s - s) < START_CLEAR:
			continue
		var pos := _curve.offset_point(s, _rng.randf_range(-lat_max, lat_max))
		var ok := true
		for a in _active:
			if pos.distance_to(a["pos"]) < MIN_GAP:
				ok = false
				break
		if not ok:
			continue
		debug_place(item, pos)
		return


## ground height (dunes), optional
var height_query: Callable


## also wrench respawn
func debug_place(item: int, pos: Vector3) -> void:
	var node := _make_node(item)
	add_child(node)
	node.global_position = pos + Vector3(0, height_query.call(pos) if height_query.is_valid() else 0.0, 0)
	_active.append({"pos": pos, "item": item, "node": node})


func _make_node(item: int) -> Node3D:
	var n := Node3D.new()
	var model := ItemModels.build(item)
	model.name = "Model"
	model.scale = Vector3.ONE * MODEL_SCALE
	model.position.y = MODEL_HEIGHT
	n.add_child(model)
	return n
