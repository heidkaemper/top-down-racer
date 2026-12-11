class_name SplitLayout
extends RefCounted
## Screen rects for 1-4 players; 2 px inset leaves a 4 px divider.

const GAP := 2.0


static func view_rects(players: int, size: Vector2) -> Array[Rect2]:
	var w := size.x
	var h := size.y
	match players:
		1:
			return [Rect2(0, 0, w, h)]
		2:
			return [Rect2(0, 0, w / 2 - GAP, h), Rect2(w / 2 + GAP, 0, w / 2 - GAP, h)]
	var q := Vector2(w / 2 - GAP, h / 2 - GAP)
	var out: Array[Rect2] = [
		Rect2(Vector2(0, 0), q), Rect2(Vector2(w / 2 + GAP, 0), q),
		Rect2(Vector2(0, h / 2 + GAP), q), Rect2(Vector2(w / 2 + GAP, h / 2 + GAP), q),
	]
	return out.slice(0, players)


static func overview_rect(players: int, size: Vector2) -> Rect2:
	if players != 3:
		return Rect2()
	return Rect2(Vector2(size.x / 2 + GAP, size.y / 2 + GAP), Vector2(size.x / 2 - GAP, size.y / 2 - GAP))


static func distance_for(players: int) -> float:
	return 75.0 if players <= 2 else 50.0
