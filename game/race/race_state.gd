class_name RaceState
extends RefCounted
## COUNTDOWN → RUNNING → FINISHING (grace after 1st human) → DONE

enum Phase { COUNTDOWN, RUNNING, FINISHING, DONE }

const LAPS := 5
const COUNTDOWN := 3.0
const FINISH_GRACE := 30.0

var phase := Phase.COUNTDOWN
var time := 0.0  ## seconds since GO

var _count: int
var _humans: Array[int]
var _countdown := COUNTDOWN
var _grace := FINISH_GRACE
var _progress: Array[float] = []
var _finish_time: Array[float] = []
var _finish_order: Array[int] = []


func _init(entrant_count: int, humans: Array[int]) -> void:
	_count = entrant_count
	_humans = humans
	for i in entrant_count:
		_progress.append(0.0)
		_finish_time.append(-1.0)


func countdown_left() -> float:
	return _countdown if phase == Phase.COUNTDOWN else 0.0


func grace_left() -> float:
	return _grace if phase == Phase.FINISHING else 0.0


func tick(dt: float, progress: Array[float], laps: Array[int]) -> void:
	if phase == Phase.DONE:
		return
	if phase == Phase.COUNTDOWN:
		_countdown -= dt
		if _countdown <= 0.0:
			phase = Phase.RUNNING
		return
	time += dt
	for i in _count:
		_progress[i] = progress[i]
		if _finish_time[i] < 0.0 and laps[i] >= LAPS:
			_finish_time[i] = time
			_finish_order.append(i)
	if phase == Phase.RUNNING:
		for h in _humans:
			if finished(h):
				phase = Phase.FINISHING
				break
	if phase == Phase.FINISHING:
		_grace -= dt
		var all_done := true
		for h in _humans:
			if not finished(h):
				all_done = false
		if all_done or _grace <= 0.0:
			phase = Phase.DONE


func finished(i: int) -> bool:
	return _finish_time[i] >= 0.0


func finish_time(i: int) -> float:
	return _finish_time[i]


## finishers in order, then by progress
func placing() -> Array[int]:
	var out: Array[int] = _finish_order.duplicate()
	var rest: Array[int] = []
	for i in _count:
		if not finished(i):
			rest.append(i)
	rest.sort_custom(func(a: int, b: int) -> bool: return _progress[a] > _progress[b])
	out.append_array(rest)
	return out


func position_of(i: int) -> int:
	return placing().find(i) + 1
