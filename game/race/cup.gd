class_name Cup
extends RefCounted
## four-race cup; all tied on top win

## Session.TRACKS indices, race order
const TRACKS := [0, 1, 2, 3]
## places 1..12
const POINTS := [15, 12, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1]

var race_index := 0
var _totals: Array[int] = []
var _last: Array[int] = []
var _last_place: Array[int] = []
var _infos: Array[Dictionary] = []
var _recorded := -1


func track_index() -> int:
	return TRACKS[race_index]


func is_last_race() -> bool:
	return race_index >= TRACKS.size() - 1


func advance() -> void:
	race_index = mini(race_index + 1, TRACKS.size() - 1)


## placing: car indices, winner first; once per race
func record(placing: Array, infos: Array[Dictionary]) -> void:
	if _recorded == race_index:
		return
	_recorded = race_index
	_infos = infos
	while _totals.size() < placing.size():
		_totals.append(0)
		_last.append(0)
		_last_place.append(0)
	for k in placing.size():
		var i: int = placing[k]
		var pts: int = POINTS[k] if k < POINTS.size() else 0
		_last[i] = pts
		_last_place[i] = k
		_totals[i] += pts


func recorded_this_race() -> bool:
	return _recorded == race_index


func total(i: int) -> int:
	return _totals[i]


func points_last_race(i: int) -> int:
	return _last[i]


## best first; ties by last race, shared rank
func standings() -> Array[Dictionary]:
	var idx: Array = range(_totals.size())
	idx.sort_custom(func(a: int, b: int) -> bool:
		if _totals[a] != _totals[b]:
			return _totals[a] > _totals[b]
		return _last_place[a] < _last_place[b])
	var out: Array[Dictionary] = []
	for k in idx.size():
		var i: int = idx[k]
		var info: Dictionary = _infos[i] if i < _infos.size() else {"name": "Auto %d" % (i + 1), "color": Color.WHITE, "is_human": false}
		var rank := k + 1
		if k > 0 and _totals[i] == out[k - 1]["total"]:
			rank = out[k - 1]["rank"]
		out.append({"index": i, "name": info["name"], "color": info["color"], "is_human": info["is_human"],
			"total": _totals[i], "last": _last[i], "rank": rank})
	return out


## all tied on most points
func winners() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in standings():
		if e["rank"] == 1:
			out.append(e)
	return out
