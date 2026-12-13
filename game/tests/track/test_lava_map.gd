extends TestCase


func _volcano() -> Array:
	var d: TrackDef = load("res://tracks/volcano_def.tres")
	var c := TrackCurve.from_def(d)
	return [d, c, LavaMap.new(d, c)]


func test_lava_flows_under_each_bridge() -> void:
	var v := _volcano()
	var d: TrackDef = v[0]
	var c: TrackCurve = v[1]
	var lava: LavaMap = v[2]
	for b in d.bridges:
		assert_true(lava.is_lava(c.point_at(b.mid())), "under the deck at %f" % b.mid())
		assert_true(lava.is_lava(c.offset_point(b.mid(), 20.0)), "river goes on beside the road at %f" % b.mid())
		assert_true(not lava.is_lava(c.point_at(b.s_from - 6.0)), "solid ground before the bridge at %f" % b.mid())


func test_lava_is_never_reachable() -> void:
	var v := _volcano()
	var d: TrackDef = v[0]
	var c: TrackCurve = v[1]
	var lava: LavaMap = v[2]
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in d.world_points():
		lo = lo.min(Vector2(p.x, p.z))
		hi = hi.max(Vector2(p.x, p.z))
	var found := 0
	var x := lo.x - TerrainBuilder.BAND
	while x <= hi.x + TerrainBuilder.BAND:
		var z := lo.y - TerrainBuilder.BAND
		while z <= hi.y + TerrainBuilder.BAND:
			var pos := Vector3(x, 0, z)
			if lava.is_lava(pos):
				found += 1
				var n := c.nearest(pos, 40.0)
				if n["distance"] < d.barrier_offset_at(n["s"]) + 0.3:
					assert_true(_on_bridge(d, n["s"]), "lava inside the barrier at s=%f" % n["s"])
					if failures.size() > 0:
						return
			z += 1.0
		x += 1.0
	assert_true(found > 200, "lava found: %d" % found)


func test_other_worlds_have_no_lava() -> void:
	var d: TrackDef = load("res://tracks/desert_def.tres")
	assert_eq(TerrainBuilder.build_lava_grid(d, TrackCurve.from_def(d)).count(), 0)


func _on_bridge(d: TrackDef, s: float) -> bool:
	for b in d.bridges:
		if s >= b.s_from and s <= b.s_to:
			return true
	return false
