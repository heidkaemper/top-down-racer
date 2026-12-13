class_name TrackDef
extends Resource
## Track: closed loop of control points (x, z) plus world style.

@export var control_points: PackedVector2Array
@export var scale := 1.0
@export_enum("track", "forest", "desert", "volcano") var world := "track"
@export var seed := 11
@export var half_width := 3.7
@export var curb_width := 0.85
@export var curb_height := 0.12
@export var runoff := 5.0
@export var start_fraction := 0.06
## empty = same width everywhere
@export var narrows: Array[NarrowZone] = []
## empty = flat
@export var dunes: Array[Dune] = []
## lava rivers under the road
@export var bridges: Array[Bridge] = []
## turbo shortcuts: gravel lanes
@export var shortcuts: Array[TrackShortcut] = []
@export var display_name := "Rennstrecke"
@export var music := "race"
## empty = normal music, a bit faster
@export var music_final_lap := "race_final_lap"

## road narrows over ROAD_RAMP, barrier more slowly over BARRIER_RAMP (funnel)
const ROAD_RAMP := 10.0
const BARRIER_RAMP := 25.0


## on the wide parts (maximum)
func barrier_offset() -> float:
	return half_width + curb_width + runoff


func half_width_at(s: float) -> float:
	var hw := half_width
	for z in narrows:
		hw = minf(hw, lerpf(half_width, z.half_width, _amount(z, s, ROAD_RAMP)))
	return hw


func barrier_offset_at(s: float) -> float:
	var off := barrier_offset()
	for z in narrows:
		off = minf(off, lerpf(barrier_offset(), z.half_width + curb_width + z.runoff, _amount(z, s, BARRIER_RAMP)))
	return off


## 0 outside .. 1 inside, smooth over ramp
static func _amount(z: NarrowZone, s: float, ramp: float) -> float:
	if s >= z.s_from and s <= z.s_to:
		return 1.0
	if s < z.s_from:
		return smoothstep(z.s_from - ramp, z.s_from, s)
	return 1.0 - smoothstep(z.s_to, z.s_to + ramp, s)


func world_points() -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in control_points:
		out.append(Vector3(p.x * scale, 0.0, p.y * scale))
	return out


## 0 on flat tracks
func height_at(s: float) -> float:
	var h := 0.0
	for d in dunes:
		var x := (s - d.s_center) / (d.length * 0.5)
		if absf(x) < 1.0:
			h += d.height * 0.5 * (1.0 + cos(PI * x))
	return h


## > 0 = uphill in driving direction
func slope_at(s: float) -> float:
	return (height_at(s + 0.5) - height_at(s - 0.5))
