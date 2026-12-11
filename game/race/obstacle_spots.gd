class_name ObstacleSpots
## obstacle spots; a spot needs s ± WINDOW free

const START_CLEAR := 40.0
const SHORTCUT_CLEAR := 15.0
const WINDOW := 8.0
const STEP := 2.0
const CORNER_GAP := 80.0
const WORK_ZONE_GAP := 60.0
const SCORE_SPAN := 16.0


static func is_free(def: TrackDef, curve: TrackCurve, s: float, start_s: float) -> bool:
	s = curve.wrap_s(s)
	if _dist(curve, s, start_s) < START_CLEAR:
		return false
	for z in def.narrows:
		if s >= z.s_from - TrackDef.ROAD_RAMP and s <= z.s_to + TrackDef.ROAD_RAMP:
			return false
	for sc in def.shortcuts:
		if _dist(curve, s, sc.s_from) < SHORTCUT_CLEAR or _dist(curve, s, sc.s_to) < SHORTCUT_CLEAR:
			return false
	return true


## fastest free spots, a third of a lap apart
static func crossings(def: TrackDef, curve: TrackCurve, line: RacingLine, start_s: float, count := 2) -> Array[float]:
	return _pick(_candidates(def, curve, line, start_s, true), curve, count, curve.length / 3.0, [])


## slowest free corner apexes, CORNER_GAP apart
static func cone_corners(def: TrackDef, curve: TrackCurve, line: RacingLine, start_s: float, count := 2) -> Array[float]:
	return _pick(_candidates(def, curve, line, start_s, false), curve, count, CORNER_GAP, [])


## fastest free spot away from cone corners
static func work_zone(def: TrackDef, curve: TrackCurve, line: RacingLine, start_s: float, corners: Array[float]) -> float:
	var got := _pick(_candidates(def, curve, line, start_s, true), curve, 1, 0.0, corners, WORK_ZONE_GAP)
	return got[0] if not got.is_empty() else curve.wrap_s(start_s + curve.length * 0.5)


static func _window_free(def: TrackDef, curve: TrackCurve, s: float, start_s: float) -> bool:
	var k := -WINDOW
	while k <= WINDOW:
		if not is_free(def, curve, s + k, start_s):
			return false
		k += STEP
	return true


## fastest or slowest first
static func _candidates(def: TrackDef, curve: TrackCurve, line: RacingLine, start_s: float, fastest: bool) -> Array:
	var out: Array = []  # [speed, s]
	var s := 0.0
	while s < curve.length:
		if _window_free(def, curve, s, start_s):
			out.append([_mean_speed(line, s) if fastest else line.speed_at(s), s])
		s += STEP
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] if fastest else a[0] < b[0])
	return out


## prefers mid-straight / mid-corner over the ends
static func _mean_speed(line: RacingLine, s: float) -> float:
	var sum := 0.0
	var n := 0
	var k := -SCORE_SPAN
	while k <= SCORE_SPAN:
		sum += line.speed_at(s + k)
		n += 1
		k += STEP
	return sum / n


static func _pick(cands: Array, curve: TrackCurve, count: int, gap: float, avoid: Array[float], avoid_gap := 0.0) -> Array[float]:
	var got: Array[float] = []
	for c in cands:
		if got.size() >= count:
			break
		var s: float = c[1]
		var ok := true
		for g in got:
			if _dist(curve, s, g) < gap:
				ok = false
		for a in avoid:
			if _dist(curve, s, a) < avoid_gap:
				ok = false
		if ok:
			got.append(s)
	return got


static func _dist(curve: TrackCurve, a: float, b: float) -> float:
	var d := fposmod(a - b, curve.length)
	return minf(d, curve.length - d)
