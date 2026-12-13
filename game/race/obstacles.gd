class_name Obstacles
extends Node3D
## world obstacles: boars, tumbleweeds, cones, lava rocks; never damage

enum Kind { BOAR, TUMBLEWEED, CONE, LAVA_ROCK }

signal hit(target: int, kind: int)
## herd about to cross
signal warned(pos: Vector3)
signal cone_knocked(pos: Vector3)

## car.tscn box 1.3 x 2.5
const CAR_HALF := Vector2(0.65, 1.25)
const BOAR_SPIN := 0.6
const CORNER_CONES := 5
const CORNER_CONE_STEP := 3.0
## beyond road edge, on inner curb
const CORNER_CONE_OUT := 0.35
const WORK_ZONE_CONES := 6
const WORK_ZONE_LENGTH := 10.0
## seconds between cone sounds, min
const CONE_SOUND_GAP := 0.08

## false: nothing starts or hits; movers keep going
var active := false
## (Vector3) -> float; unset = flat
var height_query: Callable

var curve: TrackCurve
var def: TrackDef
var rng := RandomNumberGenerator.new()
var _cars: Array[CarController] = []
var _can_hit: Callable
var _sight: Array[float] = []
var start_s := 0.0
var _crossings: Array[BoarCrossing] = []
var _tumbleweeds: Tumbleweeds
var _lava_rocks: LavaRocks
var _cones: Array[TrafficCone] = []
var _cone_sound_cd := 0.0


func setup(world: String, track_curve: TrackCurve, track_def: TrackDef, line: RacingLine, track_start_s: float,
		cars: Array[CarController], can_hit: Callable, sight: Array[float], seed: int) -> void:
	curve = track_curve
	def = track_def
	_cars = cars
	_can_hit = can_hit
	_sight = sight
	rng.seed = seed
	start_s = track_start_s
	match world:
		"forest":
			for s in ObstacleSpots.crossings(def, curve, line, start_s):
				var bc := BoarCrossing.new()
				add_child(bc)
				bc.setup(self, s)
				_crossings.append(bc)
		"desert":
			_tumbleweeds = Tumbleweeds.new()
			add_child(_tumbleweeds)
			_tumbleweeds.setup(self)
		"track":
			_build_cones(line)
		"volcano":
			_lava_rocks = LavaRocks.new()
			add_child(_lava_rocks)
			_lava_rocks.setup(self)


func crossings() -> Array[BoarCrossing]:
	return _crossings


func cones() -> Array[TrafficCone]:
	return _cones


## null outside the desert
func tumbleweeds() -> Tumbleweeds:
	return _tumbleweeds


## null outside the volcano
func lava_rocks() -> LavaRocks:
	return _lava_rocks


func car_count() -> int:
	return _cars.size()


func car(j: int) -> CarController:
	return _cars[j]


func can_hit(j: int) -> bool:
	return _can_hit.call(j)


## bots only: noticed boars / weeds
func hazards_for(car: int) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for bc in _crossings:
		if bc.seen_by(car):
			out.append_array(bc.visible_pigs())
	if _tumbleweeds:
		out.append_array(_tumbleweeds.nodes_seen_by(car))
	if _lava_rocks:
		out.append_array(_lava_rocks.nodes_seen_by(car))
	return out


## per car: notices next obstacle?
func roll_sight() -> Array[bool]:
	var out: Array[bool] = []
	for k in _cars.size():
		var chance: float = _sight[k] if k < _sight.size() else 0.0
		out.append(rng.randf() < chance)
	return out


## hittable cars within radius (CAR_HALF box)
func cars_touching(pos: Vector3, radius: float) -> Array[int]:
	var out: Array[int] = []
	if not active:
		return out
	for j in _cars.size():
		if not _can_hit.call(j):
			continue
		var local := _cars[j].global_transform.affine_inverse() * Vector3(pos.x, _cars[j].global_position.y, pos.z)
		if absf(local.x) < CAR_HALF.x + radius and absf(local.z) < CAR_HALF.y + radius:
			out.append(j)
	return out


func apply_hit(j: int, kind: int) -> void:
	match kind:
		Kind.BOAR:
			_cars[j].spin(BOAR_SPIN)
		Kind.TUMBLEWEED:
			_cars[j].scale_speed(Tumbleweeds.SLOW)
		Kind.LAVA_ROCK:
			_cars[j].scale_speed(LavaRocks.SLOW)
	hit.emit(j, kind)


func _build_cones(line: RacingLine) -> void:
	var corners := ObstacleSpots.cone_corners(def, curve, line, start_s)
	for apex in corners:
		var inner := signf(line.lateral_at(apex))
		if inner == 0.0:
			inner = 1.0
		for i in CORNER_CONES:
			var s := curve.wrap_s(apex + (i - (CORNER_CONES - 1) * 0.5) * CORNER_CONE_STEP)
			_add_cone(s, inner * (def.half_width_at(s) + CORNER_CONE_OUT))
	var wz := ObstacleSpots.work_zone(def, curve, line, start_s, corners)
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	for i in WORK_ZONE_CONES:
		var k := float(i) / (WORK_ZONE_CONES - 1)
		var s := curve.wrap_s(wz - WORK_ZONE_LENGTH * 0.5 + k * WORK_ZONE_LENGTH)
		_add_cone(s, side * def.half_width_at(s) * (1.0 - k))


func _add_cone(s: float, lat: float) -> void:
	var cone := TrafficCone.new()
	add_child(cone)
	var p := curve.offset_point(s, lat)
	cone.place(Transform3D(Basis(), Vector3(p.x, 0.0, p.z)))
	cone.height_query = ground
	cone.home_blocked = func() -> bool:
		for c in _cars:
			if c.global_position.distance_to(cone.home.origin) < 1.5:
				return true
		return false
	cone.knocked.connect(func(pos: Vector3) -> void:
		if _cone_sound_cd <= 0.0:
			_cone_sound_cd = CONE_SOUND_GAP
			cone_knocked.emit(pos))
	_cones.append(cone)


func _physics_process(dt: float) -> void:
	_cone_sound_cd = maxf(0.0, _cone_sound_cd - dt)


func ground(pos: Vector3) -> float:
	return height_query.call(pos) if height_query.is_valid() else 0.0
