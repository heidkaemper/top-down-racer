class_name EngineSound
extends Node
## Engine (virtual gearbox, two layers) and tyre squeal of one car

## engine recording: CREDITS.md
const ENGINE_ON := true
const GEARS := 4
const GEAR_SPAN := 0.27  # speed ratio per gear; top speed in 4th
const OWN_DB := -18.0
const BOT_DB := -22.0
const BOT_FULL := 4.0  # full bot volume up to here
const BOT_MAX := 32.0  # silent from here
const SMOOTH := 12.0
const SHIFT_DIP := 0.09  # seconds
## lateral acceleration (speed * yaw rate) where the tyres start / fully squeal
const SQUEAL_FROM := 16.0
const SQUEAL_FULL := 28.0
const SQUEAL_DB := 4.0  # dB relative to engine base volume
const FADE_RATE := 14.0  # glide avoids clicks

var car: CarController
var _engine: AudioStreamPlayer
var _high: AudioStreamPlayer
var _drift: AudioStreamPlayer
var _bot := false
var _base_db := 0.0
var _pitch_mul := 1.0
var _phase := 0.0
var _rpm := 0.4
var _t := 0.0
var _gear := 0
var _dip := 0.0
var _lat := 0.0
var _squeal_gain := 0.0
var _engine_gain := 1.0


## ~0.3 idle .. 1.0 before a shift; more when drifting/turbo
static func rpm_for(speed_ratio: float, throttle: float, drift_charge := 0.0,
		drifting := false, boosting := false, steer := 0.0) -> float:
	var s := clampf(absf(speed_ratio), 0.0, 1.5)
	var gear := gear_for(s)
	var frac := minf((s - gear * GEAR_SPAN) / GEAR_SPAN, 1.3)
	var rpm := (0.35 if gear == 0 else 0.5) + (0.65 if gear == 0 else 0.5) * frac
	if throttle <= 0.0:
		rpm *= 0.8
	if drifting:
		rpm += 0.1 + 0.25 * clampf(drift_charge, 0.0, 1.0)
	if boosting:
		rpm += 0.15
	rpm -= 0.06 * absf(steer)
	return rpm


static func gear_for(speed_ratio: float) -> int:
	return mini(int(absf(speed_ratio) / GEAR_SPAN), GEARS - 1)


static func pitch_for_rpm(rpm: float) -> float:
	return 0.6 + 1.2 * rpm


## (deep, bright) linear gains
static func layer_mix(rpm: float) -> Vector2:
	var x := clampf((rpm - 0.45) / 0.5, 0.0, 1.0)
	return Vector2(lerpf(1.0, 0.45, x), x)


## 0 grip .. 1 full squeal
static func squeal_for(lateral: float) -> float:
	return clampf((lateral - SQUEAL_FROM) / (SQUEAL_FULL - SQUEAL_FROM), 0.0, 1.0)


## quieter the more players share the speakers
static func own_volume(players: int) -> float:
	return OWN_DB - 3.0 * (players - 1)


static func bot_volume(distance: float) -> float:
	if distance <= BOT_FULL:
		return BOT_DB
	if distance >= BOT_MAX:
		return -80.0
	var x := 1.0 - (distance - BOT_FULL) / (BOT_MAX - BOT_FULL)
	return BOT_DB + linear_to_db(x * x)


func setup(c: CarController, players: int) -> void:
	_start(c, own_volume(players))


func setup_bot(c: CarController) -> void:
	_bot = true
	_pitch_mul = randf_range(0.9, 1.1)  # every bot sounds a little different
	_start(c, BOT_DB)


func _start(c: CarController, base: float) -> void:
	car = c
	_base_db = base
	_phase = randf() * TAU
	_engine = _player("engine", base)
	_high = _player("engine_high", base)
	_drift = _player("drift", -80.0)
	_drift.play(randf() * 2.0)  # always looping; faded by volume
	if ENGINE_ON:
		var offset := randf() * 0.4
		_engine.play(offset)
		_high.play(offset)


func _player(sound: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = Audio.stream(sound)
	p.bus = "SFX"
	p.volume_db = db
	add_child(p)
	return p


func _process(delta: float) -> void:
	if car == null:
		return
	_t += delta
	var wrecked := car.is_wrecked()
	var paused := get_tree().paused
	_engine.stream_paused = wrecked or paused
	_high.stream_paused = wrecked or paused
	_drift.stream_paused = paused
	if paused:
		return
	var inp := car.input
	var boosting := car.boost_time_left() > 0.0
	var ratio := car.forward_speed() / car.tuning.max_speed
	var on_gas := inp.throttle > 0.0
	var db := _base_db
	var dist := 0.0
	if _bot:
		dist = Audio.listener_distance(car.global_position)
		db = bot_volume(dist)

	# dip on upshift
	var gear := gear_for(ratio)
	if gear > _gear and on_gas and not wrecked:
		_dip = SHIFT_DIP
	_gear = gear
	_dip = maxf(0.0, _dip - delta)

	var target := rpm_for(ratio, inp.throttle, car.drift_charge() / car.tuning.boost_charge_2,
			car.is_drifting(), boosting, inp.steer)
	_rpm = lerpf(_rpm, target, 1.0 - exp(-SMOOTH * delta))
	var wobble := 1.0 + 0.02 * sin(_t * TAU * 0.6 + _phase) + 0.01 * sin(_t * TAU * 2.3 + _phase * 2.0)
	var pitch := pitch_for_rpm(_rpm) * _pitch_mul * wobble
	_engine.pitch_scale = pitch
	_high.pitch_scale = pitch
	var fade := 1.0 - exp(-FADE_RATE * delta)
	var load_db := (0.0 if on_gas else -5.0) + (2.0 if boosting else 0.0) - (7.0 if _dip > 0.0 else 0.0)
	_engine_gain = lerpf(_engine_gain, db_to_linear(load_db), fade)
	var mix := layer_mix(_rpm)
	_engine.volume_db = db + linear_to_db(maxf(_engine_gain * mix.x, 0.0001))
	_high.volume_db = db + linear_to_db(maxf(_engine_gain * mix.y, 0.0001))

	# full squeal when drifting/on oil, else by corner tightness
	var lat := absf(car.angular_velocity.y * car.forward_speed())
	_lat = lerpf(_lat, minf(lat, 40.0), 1.0 - exp(-8.0 * delta))
	var squeal := 1.0 if car.is_drifting() or car.slip_time_left() > 0.0 else squeal_for(_lat)
	if wrecked:
		squeal = 0.0
	var squeal_target := lerpf(0.35, 1.0, squeal) if squeal > 0.0 else 0.0
	_squeal_gain = lerpf(_squeal_gain, squeal_target, fade)
	_drift.volume_db = db + SQUEAL_DB + linear_to_db(maxf(_squeal_gain, 0.0001))
