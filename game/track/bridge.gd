class_name Bridge
extends Resource
## Deck over a lava river; s_from..s_to (no wrap over s = 0).

## min deck height at mid
const CLEARANCE := 1.8

@export var s_from := 0.0
@export var s_to := 0.0
@export var river_width := 6.0


func mid() -> float:
	return (s_from + s_to) * 0.5
