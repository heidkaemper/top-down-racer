extends TestCase

var rt: TrackRuntime


func _field() -> PickupField:
	var def: TrackDef = load("res://tracks/racetrack_def.tres")
	rt = TrackBuilder.build(def, false)
	add_to_tree(rt)
	var f := PickupField.new()
	add_to_tree(f)
	f.setup(rt.curve(), def, 7, rt.start_s)
	return f


func test_boxes_buckets_and_wrenches_on_asphalt() -> void:
	var f := _field()
	assert_eq(f.positions_of(PickupField.Item.BOX).size(), PickupField.BOXES, "lucky boxes")
	assert_eq(f.positions_of(PickupField.Item.AMMO).size(), PickupField.BUCKETS, "paint buckets")
	assert_eq(f.positions_of(PickupField.Item.WRENCH).size(), PickupField.WRENCHES, "wrenches")
	assert_eq(f.active_count(), PickupField.BOXES + PickupField.BUCKETS + PickupField.WRENCHES, "nothing else lies open")
	for p in f.positions():
		assert_eq(rt.surfaces().surface_at(p), SurfaceMap.Surface.ASPHALT, "on the road at %s" % p)


func test_full_slot_leaves_the_box() -> void:
	var f := _field()
	var p: Vector3 = f.positions_of(PickupField.Item.BOX)[0]
	assert_eq(f.try_collect(p, true), -1, "player with an item gets nothing")
	assert_eq(f.positions_of(PickupField.Item.BOX).size(), PickupField.BOXES, "box stays")


func test_box_collected_and_replaced_elsewhere() -> void:
	var f := _field()
	var p: Vector3 = f.positions_of(PickupField.Item.BOX)[0]
	assert_eq(f.try_collect(p, false), PickupField.Item.BOX, "collected a box")
	assert_eq(f.positions_of(PickupField.Item.BOX).size(), PickupField.BOXES - 1, "one gone")
	await wait_physics_frames(250)
	assert_eq(f.positions_of(PickupField.Item.BOX).size(), PickupField.BOXES, "replaced after 4 s")


func test_bucket_only_when_the_magazine_is_not_full() -> void:
	var f := _field()
	var p: Vector3 = f.positions_of(PickupField.Item.AMMO)[0]
	assert_eq(f.try_collect(p, false, false, true), -1, "full magazine leaves the bucket")
	assert_eq(f.try_collect(p, true, false, false), PickupField.Item.AMMO, "taken even with an item in the slot")
	await wait_physics_frames(250)
	assert_eq(f.positions_of(PickupField.Item.AMMO).size(), PickupField.BUCKETS, "a new bucket after 4 s")


func _free_spot(f: PickupField) -> Vector3:
	var c := rt.curve()
	var s := 0.0
	while s < c.length:
		var p := c.point_at(s)
		var ok := true
		for q in f.positions():
			if p.distance_to(q) < 5.0:
				ok = false
		if ok:
			return p
		s += 7.0
	return Vector3.ZERO


func test_wrench_taken_when_damaged_even_with_item() -> void:
	var f := _field()
	var p := _free_spot(f)
	f.debug_place(PickupField.Item.WRENCH, p)
	assert_eq(f.try_collect(p, false, false), -1, "intact car leaves the wrench")
	assert_eq(f.try_collect(p, true, true), PickupField.Item.WRENCH, "damaged car takes it even with a full slot")


func test_wrench_back_quickly_same_place() -> void:
	var f := _field()
	var p := _free_spot(f)
	f.debug_place(PickupField.Item.WRENCH, p)
	f.try_collect(p, false, true)
	await wait_physics_frames(100)
	var back := false
	for q in f.positions():
		back = back or q.distance_to(p) < 0.01
	assert_true(back, "wrench back at the same place after a short moment")
