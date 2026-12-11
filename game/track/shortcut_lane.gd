class_name ShortcutLane
extends RefCounted
## Straight lane from centre line at s_from (a) to s_to (b).

var a: Vector3
var b: Vector3
var half_width: float
var s_from: float
var s_to: float


func _init(sc: TrackShortcut, curve: TrackCurve) -> void:
	a = curve.point_at(sc.s_from)
	b = curve.point_at(sc.s_to)
	a.y = 0.0
	b.y = 0.0
	half_width = sc.half_width
	s_from = sc.s_from
	s_to = sc.s_to


static func of(def: TrackDef, curve: TrackCurve) -> Array[ShortcutLane]:
	var out: Array[ShortcutLane] = []
	for sc in def.shortcuts:
		out.append(ShortcutLane.new(sc, curve))
	return out


## horizontal, to the centre segment
func distance(p: Vector3) -> float:
	var q := Vector2(p.x, p.z)
	var a2 := Vector2(a.x, a.z)
	var ab := Vector2(b.x, b.z) - a2
	var t := clampf((q - a2).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return q.distance_to(a2 + ab * t)
