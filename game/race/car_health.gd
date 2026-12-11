class_name CarHealth
extends RefCounted
## damage bar; wreck at 0, respawn after RESPAWN_DELAY

const MAX := 100.0
const RESPAWN_DELAY := 2.0
const INVULNERABLE := 1.5
## seconds
const SHIELD_TIME := 10.0

var hp := MAX
var shield_left := 0.0
var shield: bool:
	get:
		return shield_left > 0.0
	set(on):
		shield_left = SHIELD_TIME if on else 0.0
var invulnerable := 0.0
var _wreck_left := 0.0


## true if wrecked; shield absorbs all
func damage(amount: float, _paint := false) -> bool:
	if amount <= 0.0 or invulnerable > 0.0 or is_wrecked():
		return false
	if shield:
		return false
	hp = maxf(0.0, hp - amount)
	if hp <= 0.0:
		_wreck_left = RESPAWN_DELAY
		shield = false
		return true
	return false


func repair() -> void:
	hp = MAX


func is_wrecked() -> bool:
	return _wreck_left > 0.0


## true on the respawn frame
func tick(dt: float) -> bool:
	if invulnerable > 0.0:
		invulnerable = maxf(0.0, invulnerable - dt)
	shield_left = maxf(0.0, shield_left - dt)
	if _wreck_left > 0.0:
		_wreck_left -= dt
		if _wreck_left <= 0.0:
			_wreck_left = 0.0
			hp = MAX
			invulnerable = INVULNERABLE
			return true
	return false
