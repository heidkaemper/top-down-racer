class_name SurfaceMap
extends RefCounted

## GRAVEL: shortcut lanes, slower than run-off
enum Surface { ASPHALT, CURB, GRASS, DIRT, SAND, GRAVEL, ASH }

var def: TrackDef
var curve: TrackCurve
var _lanes: Array[ShortcutLane] = []


func _init(track_def: TrackDef, track_curve: TrackCurve) -> void:
	def = track_def
	curve = track_curve
	_lanes = ShortcutLane.of(def, curve)


func surface_at(pos: Vector3) -> Surface:
	var n: Dictionary = curve.nearest(pos, def.barrier_offset() + 4.0)
	var d: float = n["distance"]
	var hw := def.half_width_at(n["s"]) if d != INF else def.half_width
	if d <= hw:
		return Surface.ASPHALT
	if d <= hw + def.curb_width:
		return Surface.DIRT if def.world == "forest" else Surface.CURB
	for lane in _lanes:
		if lane.distance(pos) <= lane.half_width:
			return Surface.GRAVEL
	return run_off()


func run_off() -> Surface:
	match def.world:
		"forest":
			return Surface.DIRT
		"desert":
			return Surface.SAND
		"volcano":
			return Surface.ASH
	return Surface.GRASS
