extends TestCase


func test_surface_bands() -> void:
	var def: TrackDef = load("res://tracks/racetrack_def.tres")
	var curve := TrackCurve.from_def(def)
	var sm := SurfaceMap.new(def, curve)
	var s := 50.0
	assert_eq(sm.surface_at(curve.offset_point(s, 0.0)), SurfaceMap.Surface.ASPHALT, "centre")
	assert_eq(sm.surface_at(curve.offset_point(s, 4.0)), SurfaceMap.Surface.CURB, "curb band")
	assert_eq(sm.surface_at(curve.offset_point(s, -7.0)), SurfaceMap.Surface.GRASS, "run-off")


func test_forest_narrow_surfaces() -> void:
	var def: TrackDef = load("res://tracks/forest_def.tres")
	var curve := TrackCurve.from_def(def)
	var sm := SurfaceMap.new(def, curve)
	assert_eq(sm.surface_at(curve.offset_point(104.0, 2.2)), SurfaceMap.Surface.ASPHALT, "narrow road")
	assert_eq(sm.surface_at(curve.offset_point(104.0, 3.0)), SurfaceMap.Surface.DIRT, "edge strip moved in")
	assert_eq(sm.surface_at(curve.offset_point(300.0, 3.0)), SurfaceMap.Surface.ASPHALT, "wide road elsewhere")
