extends TestCase


func test_race_smoke() -> void:
	var scene: Node = load("res://scenes/race.tscn").instantiate()
	var r := JoinRoster.new()
	r.join(DeviceRef.keyboard())
	scene.roster = r
	scene.bot_level = BotDriver.Level.MITTEL
	var full := InputFrame.new()
	full.throttle = 1.0
	scene.input_overrides[0] = full
	add_to_tree(scene)
	await wait_physics_frames(900)
	var state: RaceState = scene.state
	assert_eq(state.phase, RaceState.Phase.RUNNING, "race running after 15 s")
	var placing := state.placing()
	var unique := {}
	for i in placing:
		unique[i] = true
	assert_eq(unique.size(), Race.CAR_COUNT, "a distinct placing per car")
	var curve: TrackCurve = scene.track.curve()
	var moving := 0
	for i in scene.cars.size():
		var car: CarController = scene.cars[i]
		var d: float = curve.nearest(car.global_position, 40.0)["distance"]
		assert_true(d <= scene.track.def.barrier_offset(), "car %d outside the barrier (%f)" % [i, d])
		if scene.laps[i].race_progress() > 50.0:
			moving += 1
	assert_true(moving >= 6, "at least 6 cars should be racing, got %d" % moving)
	var intact := 0
	var damage := 0.0
	for h: CarHealth in scene.healths:
		if not h.is_wrecked():
			intact += 1
		damage += CarHealth.MAX - h.hp
	assert_true(intact >= 6, "the start must not wreck everybody (%d intact)" % intact)
	assert_true(damage > 0.0 or intact < 8, "some fighting should have happened")


func test_wrecked_car_collects_nothing() -> void:
	var scene: Node = load("res://scenes/race.tscn").instantiate()
	var r := JoinRoster.new()
	r.join(DeviceRef.keyboard())
	scene.roster = r
	add_to_tree(scene)
	await wait_physics_frames(2)
	scene.apply_damage(1, 100.0)
	var p: Vector3 = scene.pickups.positions_of(PickupField.Item.BOX)[0]
	var before: int = scene.pickups.active_count()
	scene.cars[1].global_position = p
	scene._try_pickup(1)
	assert_eq(scene.items[1], -1, "wrecked car must not pick anything up")
	assert_eq(scene.pickups.active_count(), before, "pick-up still there")


func test_a_box_gives_a_power_up_and_a_bucket_paint() -> void:
	var scene: Node = load("res://scenes/race.tscn").instantiate()
	var r := JoinRoster.new()
	r.join(DeviceRef.keyboard())
	scene.roster = r
	add_to_tree(scene)
	await wait_physics_frames(2)
	scene.cars[1].global_position = scene.pickups.positions_of(PickupField.Item.BOX)[0]
	scene._try_pickup(1)
	assert_true(scene.items[1] in LuckyBox.ITEMS, "a power-up out of the box: %d" % scene.items[1])
	scene.cars[2].global_position = scene.pickups.positions_of(PickupField.Item.AMMO)[0]
	scene._try_pickup(2)
	assert_eq(scene.cannons[2].ammo(), PaintCannon.START_AMMO + PaintCannon.pack_for(scene.state.position_of(2), Race.CAR_COUNT), "bucket refills the gun")


func test_the_box_item_is_locked_while_the_roulette_spins() -> void:
	var scene: Node = load("res://scenes/race.tscn").instantiate()
	var r := JoinRoster.new()
	r.join(DeviceRef.keyboard())
	scene.roster = r
	add_to_tree(scene)
	await wait_physics_frames(2)
	scene.cars[0].global_position = scene.pickups.positions_of(PickupField.Item.BOX)[0]
	scene._try_pickup(0)
	var it: int = scene.items[0]
	assert_true(it >= 0, "got something")
	assert_eq(scene.ready_item(0), -1, "not ready while it spins")
	var use := InputFrame.new()
	use.item = true
	scene._combat_step(0, use, 1.0 / 60.0)
	assert_eq(scene.items[0], it, "can't be used yet")
	scene._item_held[0] = false
	scene._roll_step(0, LuckyBox.ROLL_TIME)
	assert_eq(scene.ready_item(0), it, "ready after the roulette")


func test_the_triple_rocket_fires_three_times() -> void:
	var scene: Node = load("res://scenes/race.tscn").instantiate()
	var r := JoinRoster.new()
	r.join(DeviceRef.keyboard())
	scene.roster = r
	add_to_tree(scene)
	await wait_physics_frames(2)
	scene.give_item(0, PickupField.Item.TRIPLE)
	assert_eq(scene.charges[0], 3, "three rockets")
	var use := InputFrame.new()
	use.item = true
	var idle := InputFrame.new()
	for k in 3:
		assert_eq(scene.ready_item(0), PickupField.Item.TRIPLE, "still loaded before shot %d" % (k + 1))
		scene._combat_step(0, use, 1.0 / 60.0)
		scene._combat_step(0, idle, 1.0 / 60.0)
	assert_eq(scene.items[0], -1, "empty after the third")
	assert_eq(scene.charges[0], 0)


func test_smoke_fogs_the_player_view() -> void:
	var scene: Node = load("res://scenes/race.tscn").instantiate()
	var r := JoinRoster.new()
	r.join(DeviceRef.keyboard())
	scene.roster = r
	add_to_tree(scene)
	await wait_physics_frames(2)
	scene._on_smoked(0)
	await wait_physics_frames(1)
	var fog: Array = scene.huds[0].get_children().filter(func(c: Node) -> bool: return c is SmokeFog)
	assert_eq(fog.size(), 1, "grey fog on the player's view")


func test_a_splat_lands_on_the_view_of_the_player_ahead() -> void:
	var scene: Node = load("res://scenes/race.tscn").instantiate()
	var r := JoinRoster.new()
	r.join(DeviceRef.keyboard())
	scene.roster = r
	add_to_tree(scene)
	await wait_physics_frames(2)
	var last: int = scene.state.placing()[7]
	scene.effects.use(PickupField.Item.SPLAT, last)
	await wait_physics_frames(int(ItemEffects.SPLAT_DELAY * 60.0) + 3)
	var on_view: Array = scene.huds[0].get_children().filter(func(c: Node) -> bool: return c is PaintSplat)
	assert_eq(on_view.size(), 1, "paint on the player's view")
	scene._on_splatted(0, 3)
	await wait_physics_frames(1)
	on_view = scene.huds[0].get_children().filter(func(c: Node) -> bool: return c is PaintSplat and not c.is_queued_for_deletion())
	assert_eq(on_view.size(), 1, "a second splat replaces the first")
	var bot: int = scene.state.placing()[0] if scene.state.placing()[0] != 0 else scene.state.placing()[1]
	assert_true(scene.bots[bot].speed_factor(0.0) < scene.bots[bot].speed_factor(0.0) / BotDriver.SPLAT_SPEED, "bot ahead splatted too")


func test_the_thrower_is_told_how_many_were_hit() -> void:
	var scene: Node = load("res://scenes/race.tscn").instantiate()
	var r := JoinRoster.new()
	r.join(DeviceRef.keyboard())
	scene.roster = r
	add_to_tree(scene)
	await wait_physics_frames(2)
	scene.effects.use(PickupField.Item.SPLAT, 0)  # player is in front: five behind get paint
	await wait_physics_frames(int(ItemEffects.SPLAT_DELAY * 60.0) + 3)
	assert_eq(scene.huds[0].notice_text(), "5 Ziele getroffen", "even from the front")
	scene._on_splat_thrown(0, 0)
	assert_eq(scene.huds[0].notice_text(), "Kein Ziel getroffen", "told even when nobody was hit")
	scene._on_splat_thrown(0, 1)
	assert_eq(scene.huds[0].notice_text(), "1 Ziel getroffen", "singular")
	scene._on_splat_thrown(0, 4)
	assert_eq(scene.huds[0].notice_text(), "4 Ziele getroffen", "plural")


func test_pause_menu_toggles() -> void:
	var scene: Node = load("res://scenes/race.tscn").instantiate()
	var r := JoinRoster.new()
	r.join(DeviceRef.keyboard())
	scene.roster = r
	add_to_tree(scene)
	await wait_physics_frames(2)
	scene.toggle_pause()
	var paused := tree.paused
	var shown: bool = scene.pause_menu.visible
	scene.toggle_pause()
	assert_true(paused and shown, "Esc pauses and shows the menu")
	assert_true(not tree.paused and not scene.pause_menu.visible, "Esc again continues")
	tree.paused = false


func test_reset_spot_avoids_other_cars() -> void:
	var def: TrackDef = load("res://tracks/racetrack_def.tres")
	var curve := TrackCurve.from_def(def)
	var line := RacingLine.build(curve, def, 19.0)
	var blocked := line.point_at(100.0)
	var t: Transform3D = Race.free_spot(curve, line, def, 100.0, [blocked, blocked + Vector3(0.5, 0, 0)])
	assert_true(t.origin.distance_to(blocked) >= 3.0, "not on top of the car already there: %f" % t.origin.distance_to(blocked))
	assert_true(curve.nearest(t.origin)["distance"] <= def.half_width_at(100.0), "still on the road")


func test_each_world_gets_its_obstacle() -> void:
	for name in ["forest", "desert", "racetrack", "volcano"]:
		var scene: Node = load("res://scenes/race.tscn").instantiate()
		var r := JoinRoster.new()
		r.join(DeviceRef.keyboard())
		scene.roster = r
		scene._track_path = "res://tracks/%s.tscn" % name
		add_to_tree(scene)
		await wait_physics_frames(2)
		var obs: Obstacles = scene.obstacles
		assert_eq(obs.crossings().size(), 2 if name == "forest" else 0, "%s crossings" % name)
		assert_eq(obs.tumbleweeds() != null, name == "desert", "%s tumbleweeds" % name)
		assert_eq(obs.cones().size(), 16 if name == "racetrack" else 0, "%s cones" % name)
		assert_eq(obs.lava_rocks() != null, name == "volcano", "%s lava rocks" % name)
		scene.queue_free()
		await wait_physics_frames(2)


func test_chosen_colours() -> void:
	var scene: Node = load("res://scenes/race.tscn").instantiate()
	var r := JoinRoster.new()
	r.join(DeviceRef.joypad(0))
	(r.players[0]["settings"] as PlayerSettings).color = 5
	r.join(DeviceRef.joypad(1))
	(r.players[1]["settings"] as PlayerSettings).color = 0
	scene.roster = r
	add_to_tree(scene)
	await wait_physics_frames(2)
	var cols: Array[int] = scene.car_colors
	assert_eq(cols[0], 5, "player 1 keeps colour 5")
	assert_eq(cols[1], 0, "player 2 keeps colour 0")
	for c in cols:
		assert_eq(cols.count(c), 1, "no colour twice: %s" % [cols])
	for i in range(2, Race.CAR_COUNT):
		assert_true(not scene.car_name(i).contains(Race.COLOR_NAMES[5]), "no bot named after player 1's colour")
	scene.queue_free()
	await wait_physics_frames(2)


func test_each_player_picks_a_view() -> void:
	var scene: Node = load("res://scenes/race.tscn").instantiate()
	var r := JoinRoster.new()
	r.join(DeviceRef.joypad(0))
	r.join(DeviceRef.joypad(1))
	(r.players[1]["settings"] as PlayerSettings).view = PlayerSettings.View.HINTEN
	scene.roster = r
	add_to_tree(scene)
	await wait_physics_frames(2)
	var split: SplitScreen = scene._split
	assert_true(split.cameras[0] is FollowCamera, "player 1 from above")
	assert_true(split.cameras[1] is ChaseCamera, "player 2 behind the car")
	assert_true(split.cameras[1].environment != null and split.cameras[1].environment.fog_enabled, "fog only behind the car")
	assert_true(split.cameras[0].environment == null, "the view from above keeps the plain world")
	var a: SubViewportContainer = split._containers[0]
	var b: SubViewportContainer = split._containers[1]
	assert_true(b.position.x > a.position.x and absf(b.position.y - a.position.y) < 1.0, "two views side by side")
	(r.players[0]["settings"] as PlayerSettings).view = PlayerSettings.View.HINTEN
	scene._apply_views()
	assert_true(split.cameras[0] is ChaseCamera, "switched in the pause menu")
	scene.queue_free()
	await wait_physics_frames(2)
