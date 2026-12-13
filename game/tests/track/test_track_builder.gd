extends TestCase

var _def: TrackDef
var _rt: TrackRuntime


func _build() -> void:
	_def = load("res://tracks/racetrack_def.tres")
	_rt = TrackBuilder.build(_def, false)
	add_to_tree(_rt)


func test_start_slots() -> void:
	_build()
	var curve := _rt.curve()
	var sm := _rt.surfaces()
	assert_eq(_rt.start_slots.size(), TrackBuilder.START_SLOTS, "a start slot for every car")
	for i in _rt.start_slots.size():
		var t: Transform3D = _rt.start_slots[i]
		assert_eq(sm.surface_at(t.origin), SurfaceMap.Surface.ASPHALT, "slot %d on asphalt" % i)
		var n: Dictionary = curve.nearest(t.origin)
		var behind := curve.wrap_s(_rt.start_s - n["s"])
		assert_true(behind > 0.0 and behind < 60.0, "slot %d behind the start line" % i)
		assert_true((-t.basis.z).dot(curve.tangent_at(n["s"])) > 0.95, "slot %d faces forward" % i)
		for j in range(i + 1, _rt.start_slots.size()):
			assert_true(t.origin.distance_to(_rt.start_slots[j].origin) >= 2.6, "slots %d/%d too close" % [i, j])


func test_barrier_distance() -> void:
	_build()
	var curve := _rt.curve()
	var lines := BarrierBuilder.barrier_points(_def, curve)
	var lanes := ShortcutLane.of(_def, curve)
	var total := 0
	for line: PackedVector3Array in lines:
		for p in line:
			if _beside_lane(p, lanes):
				continue  # shortcut lane barriers
			total += 1
			assert_true(curve.nearest(p, 30.0)["distance"] >= _def.barrier_offset() - 0.1, "barrier point too close to track at %s" % p)
			if failures.size() > 0:
				return
	assert_true(total > int(curve.length) , "barrier should cover both sides (got %d points)" % total)


func test_forest_barrier_follows_the_funnel() -> void:
	var def: TrackDef = load("res://tracks/forest_def.tres")
	var curve := TrackCurve.from_def(def)
	var covered := {}
	var lanes := ShortcutLane.of(def, curve)
	for line: PackedVector3Array in BarrierBuilder.barrier_points(def, curve):
		for p in line:
			if _beside_lane(p, lanes):
				continue  # shortcut lane barriers
			var n: Dictionary = curve.nearest(p, 30.0)
			assert_true(n["distance"] >= def.half_width_at(n["s"]) + def.curb_width + 0.2, "barrier on the road at s=%f" % n["s"])
			assert_true(n["distance"] <= def.barrier_offset_at(n["s"]) + 0.3, "barrier not moved in at s=%f" % n["s"])
			if failures.size() > 0:
				return
			var b := int(n["s"]) / 5
			covered[b] = covered.get(b, 0) + 1
	for b in range(50 / 5, 160 / 5):
		assert_true(covered.get(b, 0) >= 2, "gap in the barrier around s=%d" % (b * 5))


func test_forest_bakes_and_starts_on_the_road() -> void:
	var rt: TrackRuntime = load("res://tracks/forest.tscn").instantiate()
	add_to_tree(rt)
	assert_eq(rt.def.world, "forest")
	assert_eq(rt.start_slots.size(), TrackBuilder.START_SLOTS)
	for t: Transform3D in rt.start_slots:
		assert_eq(rt.surfaces().surface_at(t.origin), SurfaceMap.Surface.ASPHALT)


func test_desert_bakes_and_starts_on_the_road() -> void:
	var rt: TrackRuntime = load("res://tracks/desert.tscn").instantiate()
	add_to_tree(rt)
	assert_eq(rt.def.world, "desert")
	for t: Transform3D in rt.start_slots:
		assert_eq(rt.surfaces().surface_at(t.origin), SurfaceMap.Surface.ASPHALT)


func test_desert_runtime_reports_dune_height() -> void:
	var rt: TrackRuntime = load("res://tracks/desert.tscn").instantiate()
	add_to_tree(rt)
	var dune: Dune = rt.def.dunes[0]
	var top := rt.curve().offset_point(dune.s_center, 1.0)
	assert_almost(rt.height_at_pos(top), dune.height, 0.05, "on the crest")
	var t := rt.curve().tangent_at(dune.s_center - 7.0)
	assert_true(rt.ground_at(rt.curve().point_at(dune.s_center - 7.0), t).y > 0.02, "uphill towards the crest")
	var flat: TrackRuntime = load("res://tracks/racetrack.tscn").instantiate()
	add_to_tree(flat)
	assert_almost(flat.height_at_pos(flat.curve().point_at(100.0)), 0.0, 0.0001, "racetrack is flat")


func test_desert_ground_query() -> void:
	var rt: TrackRuntime = load("res://tracks/desert.tscn").instantiate()
	add_to_tree(rt)
	var dune: Dune = rt.def.dunes[0]
	var s := dune.s_center - 7.0
	var g := rt.ground_at(rt.curve().point_at(s), rt.curve().tangent_at(s))
	assert_true(g.x > 0.3 and g.y > 0.02, "height and uphill slope: %s" % g)
	var back := rt.ground_at(rt.curve().point_at(s), -rt.curve().tangent_at(s))
	assert_true(back.y < -0.02, "downhill the other way: %s" % back)
	var b := rt.road_basis(rt.curve().point_at(s))
	assert_true(b.y.normalized().dot(rt.curve().tangent_at(s)) < -0.02, "road normal leans back on the uphill")


static func _beside_lane(p: Vector3, lanes: Array[ShortcutLane]) -> bool:
	for lane in lanes:
		if lane.distance(p) <= lane.half_width + BarrierBuilder.LANE_MARGIN + 0.1:
			return true
	return false


func test_volcano_bakes_with_lava_and_starts_on_the_road() -> void:
	var rt: TrackRuntime = load("res://tracks/volcano.tscn").instantiate()
	add_to_tree(rt)
	assert_eq(rt.def.world, "volcano")
	assert_true(rt.get_node("Lava").get_child_count() > 0, "lava mesh baked")
	for t: Transform3D in rt.start_slots:
		assert_eq(rt.surfaces().surface_at(t.origin), SurfaceMap.Surface.ASPHALT)


func test_no_stale_baked_meshes() -> void:
	for name in ["racetrack", "forest", "desert", "volcano"]:
		var scene := FileAccess.get_file_as_string("res://tracks/%s.tscn" % name)
		var dir := "res://tracks/generated/%s" % name
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".res"):
				assert_true(scene.contains("%s/%s" % [dir, f]), "%s: unused %s" % [name, f])
				if failures.size() > 0:
					return
