class_name BotDriver
extends RefCounted
## bot input from the racing line; same physics as players

enum Level { LEICHT, MITTEL, SCHWER }

const SPEED_FACTOR := [0.82, 0.92, 1.0]
const LINE_NOISE := [1.2, 0.6, 0.2]
## pace per bot, shuffled so the field strings out
const PACES := [1.0, 0.993, 0.985, 0.977, 0.97, 0.962, 0.955, 0.947, 0.94, 0.925, 0.91]
## rubber band: track units without pull; full at RUBBER_GAP
const RUBBER_DEAD_ZONE := 8.0
const RUBBER_GAP := 90.0
const RUBBER_AHEAD := 0.15
const RUBBER_BEHIND := 0.10
const RUBBER_STRENGTH := [1.3, 1.0, 0.7]
## pace wave; period WAVE_PERIOD seconds
const WAVE_AMP := 0.03
const WAVE_PERIOD := [25.0, 40.0]
## seconds between mistakes [min, max], per level
const MISTAKE_EVERY := [[5.0, 10.0], [8.0, 15.0], [13.0, 22.0]]
const MISTAKE_TIME := 0.8
const MISTAKE_STEER := 0.6
const LIFT_TIME := [1.0, 1.8]
const STUCK_TIME := 3.0
const STUCK_MIN_PROGRESS := 4.0  ## track units per STUCK_TIME
const AVOID_RANGE := 8.0
const AVOID_ANGLE := deg_to_rad(25.0)
const AVOID_SHIFT := 2.2
## chance to notice an obstacle, by level
const SIGHT := [0.5, 0.75, 0.9]
const HAZARD_RANGE := 20.0
const HAZARD_ANGLE := deg_to_rad(30.0)
## slow down within this of a boar
const BOAR_RANGE := 25.0
const BOAR_CAUTION := 0.8
## seconds on target before firing, by level
const AIM_TIME := [1.2, 0.8, 0.5]
const BURST_HOLD := 0.35
const BURST_PAUSE := 2.0
## seconds: slower, no shooting
const SPLAT_TIME := 4.0
const SPLAT_SPEED := 0.9
## while splatted: weave (track units, rad/s), more mistakes
const SPLAT_WEAVE := 1.8
const SPLAT_WEAVE_RATE := 3.2
const SPLAT_MISTAKES := 3.0

var level: Level
var pace := 1.0
var speed_scale := 1.0  ## e.g. 0.6 cool-down after finish
var _line: RacingLine
var _curve: TrackCurve
var _noise := FastNoiseLite.new()
var _last_s := -1.0
var _window_t := 0.0
var _window_progress := 0.0
var _stuck := false
var _aim := 0.0
var _fire_hold := 0.0
var _fire_pause := 0.0
var mistakes_made := 0
var _rng := RandomNumberGenerator.new()
var _next_mistake := 0.0
var _mistake_left := 0.0
var _mistake_steer := 0.0
var _lift := false
var _splat := 0.0
var _smoke := 0.0  ## smoke: wobble but keep pace
var _wave_t := 0.0
var _wave_period := 30.0


func _init(line: RacingLine, curve: TrackCurve, lvl: Level, seed: int, bot_pace := 1.0) -> void:
	_line = line
	_curve = curve
	level = lvl
	pace = bot_pace
	_noise.seed = seed
	_noise.frequency = 0.02
	_rng.seed = seed
	_next_mistake = _mistake_interval()
	_wave_period = _rng.randf_range(WAVE_PERIOD[0], WAVE_PERIOD[1])
	_wave_t = _rng.randf_range(0.0, _wave_period)


## gap_to_player > 0: ahead of nearest player
func drive(car: CarController, others: Array, dt: float, gap_to_player: float, hazards: Array[Node3D] = []) -> InputFrame:
	var f := InputFrame.new()
	var pos := car.global_position
	var n := _curve.nearest(pos, 40.0)
	var s: float = n["s"] if n["distance"] != INF else maxf(_last_s, 0.0)
	_track_progress(s, dt)
	_splat = maxf(0.0, _splat - dt)
	_smoke = maxf(0.0, _smoke - dt)
	_wave_t += dt
	var speed := car.forward_speed()
	var factor := speed_factor(gap_to_player)

	var look := 6.0 + 0.4 * maxf(speed, 0.0)
	var ts := s + look
	var lat: float = _line.lateral_at(ts) + _noise.get_noise_1d(ts) * LINE_NOISE[level]
	var fwd := -car.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := fwd.cross(Vector3.UP)
	for o in others:
		var other: Node3D = o
		if other == car or (other is CarController and other.is_wrecked()):
			continue
		var rel := other.global_position - pos
		rel.y = 0.0
		if rel.length() < AVOID_RANGE and rel.length() > 0.1 and absf(fwd.angle_to(rel)) < AVOID_ANGLE:
			lat -= signf(rel.dot(right)) * AVOID_SHIFT
			break
	var caution := 1.0
	var nearest := HAZARD_RANGE
	var shift := 0.0
	for h in hazards:
		if not is_instance_valid(h) or not h.visible:
			continue
		var rel := h.global_position - pos
		rel.y = 0.0
		var d := rel.length()
		if d < 0.1 or absf(fwd.angle_to(rel)) > HAZARD_ANGLE:
			continue
		if d < nearest:
			nearest = d
			shift = -(1.0 if rel.dot(right) >= 0.0 else -1.0) * AVOID_SHIFT
		if d < BOAR_RANGE and h.is_in_group("boar"):
			caution = BOAR_CAUTION
	lat += shift
	if _splat > 0.0 or _smoke > 0.0:
		lat += sin(_wave_t * SPLAT_WEAVE_RATE) * SPLAT_WEAVE
	var lat_lim := _line.max_lateral_at(ts) + 0.6
	lat = clampf(lat, -lat_lim, lat_lim)
	var target := _curve.offset_point(ts, lat)
	var to := target - pos
	to.y = 0.0
	var ang := fwd.signed_angle_to(to, Vector3.UP)  # > 0: target on the left
	f.steer = clampf(-ang * 2.5, -1.0, 1.0)
	_update_mistake(dt)
	if _mistake_left > 0.0 and not _lift:
		f.steer = clampf(f.steer + _mistake_steer, -1.0, 1.0)

	var want := minf(_line.speed_at(s), _line.speed_at(s + maxf(speed, 0.0) * 0.6)) * factor * caution
	if speed < want - 0.5:
		f.throttle = 1.0
	elif speed > want + 1.5:
		f.brake = clampf((speed - want) / 5.0, 0.0, 1.0)
	else:
		f.throttle = 0.3
	if _mistake_left > 0.0 and _lift:
		f.throttle = 0.0
		f.brake = 0.0
	if level == Level.SCHWER and want < 0.7 * car.tuning.max_speed and absf(f.steer) > 0.5 and speed > car.tuning.drift_min_speed:
		f.drift = true

	return f


func speed_factor(gap_to_player: float) -> float:
	var g := signf(gap_to_player) * maxf(absf(gap_to_player) - RUBBER_DEAD_ZONE, 0.0)
	var r := clampf(g / (RUBBER_GAP - RUBBER_DEAD_ZONE), -1.0, 1.0)
	var k: float = RUBBER_STRENGTH[level]
	var rubber := 1.0 - RUBBER_AHEAD * r * k if r > 0.0 else 1.0 - RUBBER_BEHIND * r * k
	var splat := SPLAT_SPEED if _splat > 0.0 else 1.0
	var wave := 1.0 + WAVE_AMP * sin(TAU * _wave_t / _wave_period)
	return SPEED_FACTOR[level] * pace * speed_scale * rubber * splat * wave


func splat(duration: float) -> void:
	_splat = maxf(_splat, duration)


func smoke(duration: float) -> void:
	_smoke = maxf(_smoke, duration)


func is_splatted() -> bool:
	return _splat > 0.0


func _mistake_interval() -> float:
	var span: Array = MISTAKE_EVERY[level]
	return _rng.randf_range(span[0], span[1])


func _update_mistake(dt: float) -> void:
	if _mistake_left > 0.0:
		_mistake_left -= dt
		return
	_next_mistake -= dt * (SPLAT_MISTAKES if _splat > 0.0 else 1.0)
	if _next_mistake <= 0.0:
		_lift = _rng.randf() < 0.5
		_mistake_left = _rng.randf_range(LIFT_TIME[0], LIFT_TIME[1]) if _lift else MISTAKE_TIME
		_mistake_steer = MISTAKE_STEER if _rng.randf() < 0.5 else -MISTAKE_STEER
		mistakes_made += 1
		_next_mistake = _mistake_interval()


## < STUCK_MIN_PROGRESS in STUCK_TIME (pinned, barrier, wrong way)
func wants_reset() -> bool:
	return _stuck


func reset_done() -> void:
	_stuck = false
	_window_t = 0.0
	_window_progress = 0.0
	_last_s = -1.0


func _track_progress(s: float, dt: float) -> void:
	if _last_s >= 0.0:
		var d := s - _last_s
		var length := _curve.length
		if d > length / 2.0:
			d -= length
		elif d < -length / 2.0:
			d += length
		_window_progress += d
	_last_s = s
	_window_t += dt
	if _window_t >= STUCK_TIME:
		_stuck = _window_progress < STUCK_MIN_PROGRESS
		_window_t = 0.0
		_window_progress = 0.0


## x = fire cannon, y = use power-up; _place unused
func combat(car: CarController, others: Array, item: int, hp: float, dt := 1.0 / 60.0, _place := 0) -> Vector2i:
	var pos := car.global_position
	var fwd := -car.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var fire := 0
	var use := 0
	var ahead := INF
	var ahead_narrow := INF
	var behind := INF
	var near := INF  # any direction (glove)
	for o in others:
		var other: Node3D = o
		if other == car or (other is CarController and other.is_wrecked()):
			continue
		var rel := other.global_position - pos
		rel.y = 0.0
		var dist := rel.length()
		if dist < 0.1:
			continue
		var ang := fwd.angle_to(rel)
		if ang < deg_to_rad(10.0):
			ahead = minf(ahead, dist)
		if ang < deg_to_rad(8.0):
			ahead_narrow = minf(ahead_narrow, dist)
		if ang > deg_to_rad(150.0):
			behind = minf(behind, dist)
		near = minf(near, dist)
	# short bursts (~4 balls), then pause
	_fire_hold = maxf(0.0, _fire_hold - dt)
	if _fire_hold <= 0.0:
		_fire_pause = maxf(0.0, _fire_pause - dt)
	if ahead <= 25.0:
		_aim += dt
		if _aim >= AIM_TIME[level] and _fire_hold <= 0.0 and _fire_pause <= 0.0:
			_fire_hold = BURST_HOLD
			_fire_pause = BURST_PAUSE
	else:
		_aim = 0.0
	if _fire_hold > 0.0 and _splat <= 0.0:
		fire = 1
	match item:
		PickupField.Item.TURBO:
			use = 1 if _line.speed_at(_last_s + 10.0) >= 0.95 * car.tuning.max_speed else 0
		PickupField.Item.OIL:
			use = 1 if behind <= 12.0 else 0
		PickupField.Item.GLOVE:
			use = 1 if near <= ItemEffects.GLOVE_RANGE * 0.85 else 0
		PickupField.Item.ROCKET, PickupField.Item.TRIPLE:
			use = 1 if ahead_narrow <= 40.0 else 0
		PickupField.Item.SMOKE:
			use = 1 if behind <= 15.0 else 0
		PickupField.Item.SHIELD:
			use = 1
		PickupField.Item.WRENCH:
			use = 1 if hp < 50.0 else 0
		PickupField.Item.SPLAT:  # hits at least five cars
			use = 1
	return Vector2i(fire, use)
