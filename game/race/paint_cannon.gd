class_name PaintCannon
extends RefCounted
## paint gun; refilled only by buckets

const MAGAZINE := 30
const START_AMMO := 10
const PACK_FRONT := 5
const PACK_BACK := 15
const INTERVAL := 0.12
const DAMAGE := 2.5  ## higher: ammo is scarce

var _ammo := START_AMMO
var _wait := 0.0  ## seconds to next shot


## race start: a third full
func reset() -> void:
	_ammo = START_AMMO
	_wait = 0.0


## wreck: stop burst, keep ammo
func cancel_burst() -> void:
	_wait = INTERVAL


func tick(dt: float, holding: bool) -> int:
	_wait = maxf(0.0, _wait - dt)
	if holding and _ammo > 0 and _wait <= 0.0:
		_ammo -= 1
		_wait = INTERVAL
		return 1
	return 0


func ammo() -> int:
	return _ammo


func is_full() -> bool:
	return _ammo >= MAGAZINE


## place 1 = leading
static func pack_for(place: int, count: int) -> int:
	if count <= 1:
		return roundi((PACK_FRONT + PACK_BACK) * 0.5)
	var f := clampf(float(place - 1) / (count - 1), 0.0, 1.0)
	return roundi(lerpf(PACK_FRONT, PACK_BACK, f))


## false if magazine full
func add_ammo(amount: int) -> bool:
	if is_full():
		return false
	_ammo = mini(MAGAZINE, _ammo + amount)
	return true


## 0..1
func ready_fraction() -> float:
	return float(_ammo) / MAGAZINE
