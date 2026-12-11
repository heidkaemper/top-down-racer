class_name SpeedClass
## race-wide speed class, scales every car alike

const NAMES := ["Gemütlich", "Normal", "Schnell"]
const FACTORS := [0.75, 0.88, 1.0]
const DEFAULT := 1


static func tuning(base: CarTuning, cls: int) -> CarTuning:
	var t: CarTuning = base.duplicate()
	var k: float = FACTORS[clampi(cls, 0, FACTORS.size() - 1)]
	t.max_speed = base.max_speed * k
	t.accel = base.accel * k
	t.boost_accel = base.boost_accel * k
	return t
