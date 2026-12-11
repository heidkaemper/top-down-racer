class_name Slipstream
extends RefCounted
## slipstream: speed bonus behind another car

const RANGE := 12.0
const MIN_GAP := 1.5
const LATERAL := 1.6
const MAX_ANGLE := 30.0
const MIN_SPEED := 8.0
const BUILD := 0.5  ## seconds to build up / fade


static func in_wake(pos: Vector3, fwd: Vector3, speed: float, other_pos: Vector3, other_fwd: Vector3, other_speed: float) -> bool:
	if speed < MIN_SPEED or other_speed < MIN_SPEED:
		return false
	if fwd.dot(other_fwd) < cos(deg_to_rad(MAX_ANGLE)):
		return false
	var rel := other_pos - pos
	rel.y = 0.0
	var along := rel.dot(fwd)
	if along < MIN_GAP or along > RANGE:
		return false
	return absf(rel.dot(fwd.cross(Vector3.UP))) <= LATERAL


## 0..1
static func step(draft: float, wake: bool, dt: float) -> float:
	return clampf(draft + (dt if wake else -dt) / BUILD, 0.0, 1.0)
