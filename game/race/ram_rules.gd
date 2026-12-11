class_name RamRules
extends RefCounted
## ram damage from closing speed; x = hit car, y = rammer

const MIN_IMPACT := 4.0
const MAX_IMPACT := 20.0
const MIN_DAMAGE := 3.0
const MAX_DAMAGE := 12.0


static func damage(impact: float, turbo: bool) -> Vector2:
	if impact < MIN_IMPACT:
		return Vector2.ZERO
	var t := clampf((impact - MIN_IMPACT) / (MAX_IMPACT - MIN_IMPACT), 0.0, 1.0)
	var hit := lerpf(MIN_DAMAGE, MAX_DAMAGE, t)
	var rammer := hit * 0.5
	if turbo:
		hit *= 2.0
	return Vector2(hit, rammer)


## zero if target protected (invulnerable, shield, wreck)
static func split(impact: float, turbo: bool, target_open: bool) -> Vector2:
	return damage(impact, turbo) if target_open else Vector2.ZERO
