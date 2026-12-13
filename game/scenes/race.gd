class_name Race
extends Node3D
## Race, 8 cars. Args: --players=N --autodrive --bots=leicht|mittel|schwer --speed=gemuetlich|normal|schnell --paused --track=racetrack|forest|desert|volcano

const CAR_COUNT := 12
const ROCKET_DAMAGE := 30.0
## seconds
const ROCKET_STUN := 1.6
## triple rocket: shots / bot pause between shots
const TRIPLE_SHOTS := 3
const TRIPLE_GAP := 0.6
const COLOR_NAMES := ["Rot", "Blau", "Gelb", "Grün", "Lila", "Pink", "Orange", "Türkis", "Limette", "Braun", "Marine", "Grau"]

var roster: JoinRoster
var bot_level: BotDriver.Level = BotDriver.Level.MITTEL
var speed_class := SpeedClass.DEFAULT
var track: TrackRuntime
var line: RacingLine
var cars: Array[CarController] = []
var bots: Array[BotDriver] = []
var laps: Array[LapTracker] = []
var huds: Array[PlayerHud] = []
var healths: Array[CarHealth] = []
var items: Array[int] = []  # PickupField.Item or -1
## multi-shot power-ups, else 0
var charges: Array[int] = []
var cannons: Array[PaintCannon] = []
var fxs: Array[CarFx] = []
var projectiles: Projectiles
var pickups: PickupField
var obstacles: Obstacles
var _box_rng := RandomNumberGenerator.new()
var effects: ItemEffects
var pause_menu: PauseMenu
var state: RaceState
var human_indices: Array[int] = []
## humans keep theirs, bots get the rest
var car_colors: Array[int] = []
## index = car index
var aids: Array[DriverAids] = []
## tests only
var input_overrides := {}

var _source := InputSource.new()
var _autodrive := false
var _time := 0.0
var _done_timer := -1.0
var _split: SplitScreen
var _track_path := "res://tracks/racetrack.tscn"
var _item_held: Array[bool] = []
## seconds; item locked meanwhile
var _roll_left: Array[float] = []
var _item_wait: Array[float] = []  # bots: pause between triple rockets
var _last_countdown := -1
var _final_lap_music := false
var _arg_track := ""
## share of the car's corner grip
const BOT_CORNER_MARGIN := 0.85
## seconds after GO
const OBSTACLES_AFTER := 5.0
var _finish_seen: Array[bool] = []


func _ready() -> void:
	_read_args()
	setup_from_session()
	if _arg_track != "":
		_track_path = "res://tracks/%s.tscn" % _arg_track
	track = load(_track_path).instantiate()
	add_child(track)
	add_child(WorldLook.create(track.def.world))
	var tuning := SpeedClass.tuning(load("res://cars/default_tuning.tres"), speed_class)
	line = RacingLine.build(track.curve(), track.def, tuning.max_speed, tuning.corner_grip * BOT_CORNER_MARGIN)
	var slots := track.start_slots.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in range(slots.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = slots[i]
		slots[i] = slots[j]
		slots[j] = tmp
	var humans := roster.players.size()
	var paces := BotDriver.PACES.duplicate()
	_assign_colors(humans)
	paces.shuffle()
	for i in CAR_COUNT:
		var car: CarController = load("res://cars/car.tscn").instantiate()
		car.tuning = tuning
		add_child(car)
		car.setup(color_of(i))
		car.surface_query = track.surfaces().surface_at
		car.ground_query = track.ground_at
		car.global_transform = slots[i]
		if i < humans:
			human_indices.append(i)
		cars.append(car)
		bots.append(BotDriver.new(line, track.curve(), bot_level, i + 1, paces[maxi(i - humans, 0) % paces.size()]))
		laps.append(LapTracker.new(track.curve(), track.checkpoint_s, track.shortcut_spans()))
		healths.append(CarHealth.new())
		items.append(-1)
		charges.append(0)
		_item_wait.append(0.0)
		var cannon := PaintCannon.new()
		cannon.reset()
		cannons.append(cannon)
		_item_held.append(false)
		_roll_left.append(0.0)
		var fx := CarFx.new()
		add_child(fx)
		fx.setup(car, color_of(i))
		fxs.append(fx)
		car.rammed.connect(_on_rammed.bind(i))
	for k in humans:
		var dev: DeviceRef = roster.players[k]["device"]
		aids.append(DriverAids.new(_settings_of(k), dev.kind == DeviceRef.Kind.KEYBOARD))
	_setup_combat(rng.randi())
	state = RaceState.new(CAR_COUNT, human_indices)
	_setup_views()
	_setup_audio()
	pause_menu = PauseMenu.new()
	pause_menu.roster = roster
	add_child(pause_menu)
	pause_menu.resume_requested.connect(toggle_pause)
	add_child(ScreenshotOnArgs.new())


## Esc / Start
func toggle_pause() -> void:
	var tree := get_tree()
	if tree.paused:
		pause_menu.close()
		_apply_views()
		tree.paused = false
	else:
		tree.paused = true
		pause_menu.open()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or state == null:
		return
	var esc: bool = event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE
	var start: bool = event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START
	if esc or start:
		get_viewport().set_input_as_handled()
		toggle_pause()


## unless a test already set them
func setup_from_session() -> void:
	var session := get_node_or_null("/root/Session")
	if roster == null:
		roster = session.roster if session else JoinRoster.new()
		if session:
			bot_level = session.bot_level
			speed_class = session.speed_class
			_track_path = session.track_path
	if roster.players.is_empty():
		roster.join(DeviceRef.keyboard())


func _read_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--players="):
			roster = JoinRoster.new()
			for i in clampi(int(a.substr(10)), 1, 4):
				roster.join(DeviceRef.joypad(100 + i))
		elif a.begins_with("--track="):
			_arg_track = a.substr(8)
		elif a == "--autodrive":
			_autodrive = true
		elif a == "--paused":
			toggle_pause.call_deferred()
		elif a.begins_with("--bots="):
			bot_level = ["leicht", "mittel", "schwer"].find(a.substr(7)) as BotDriver.Level
		elif a.begins_with("--speed="):
			speed_class = maxi(["gemuetlich", "normal", "schnell"].find(a.substr(8)), 0)
			if bot_level < 0:
				bot_level = BotDriver.Level.MITTEL


func _setup_views() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_split = SplitScreen.new()
	layer.add_child(_split)
	var targets: Array[Node3D] = []
	for i in human_indices:
		targets.append(cars[i])
	var bounds := AABB()
	var first := true
	for p in track.def.world_points():
		if first:
			bounds = AABB(p, Vector3.ZERO)
			first = false
		else:
			bounds = bounds.expand(p)
	bounds = bounds.grow(track.def.barrier_offset())
	var chase: Array[bool] = []
	for k in human_indices.size():
		chase.append(_settings_of(k).view == PlayerSettings.View.HINTEN)
	_split.setup(targets, true, bounds, chase, track.height_at_pos, WorldLook.chase_environment(track.def.world))
	for i in human_indices.size():
		var hud := PlayerHud.new()
		hud.color = color_of(human_indices[i])
		_split.overlay(i).add_child(hud)
		huds.append(hud)
	if _split.overview_overlay():
		var markers := OverviewMarkers.new()
		markers.camera = _split.overview_camera
		for i in CAR_COUNT:
			markers.cars.append(cars[i])
			markers.colors.append(color_of(i))
			markers.human.append(i in human_indices)
		_split.overview_overlay().add_child(markers)


func _physics_process(dt: float) -> void:
	if state == null:
		return
	_time += dt
	obstacles.active = state.phase != RaceState.Phase.COUNTDOWN and state.time >= OBSTACLES_AFTER
	var progress: Array[float] = []
	var lap_counts: Array[int] = []
	for i in CAR_COUNT:
		var car := cars[i]
		var shielded := healths[i].shield
		var back := healths[i].tick(dt)
		if shielded and not healths[i].shield:
			Audio.play_at("shield_pop", cars[i].global_position)
		if back:
			_respawn(i)
		_roll_step(i, dt)
		_item_wait[i] = maxf(0.0, _item_wait[i] - dt)
		if healths[i].is_wrecked():
			car.input = InputFrame.new()
			progress.append(laps[i].race_progress())
			lap_counts.append(laps[i].laps_completed)
			fxs[i].update(healths[i], dt)
			continue
		var f: InputFrame
		var bot_driven := false
		if state.phase == RaceState.Phase.COUNTDOWN:
			f = InputFrame.new()
		elif input_overrides.has(i):
			f = input_overrides[i]
		elif i in human_indices and not state.finished(i) and not _autodrive:
			f = roster.input_for(i, _source)
			aids[i].apply(f, car, track.curve(), track.def, dt)
		else:
			bot_driven = true
			var bot := bots[i]
			bot.speed_scale = 0.6 if state.finished(i) else 1.0
			f = bot.drive(car, cars, dt, _gap_to_player(i), obstacles.hazards_for(i))
			if not state.finished(i):
				var c := bot.combat(car, cars, ready_item(i), healths[i].hp, dt, state.position_of(i))
				f.fire = c.x == 1
				f.item = c.y == 1
			if bot.wants_reset():
				_reset_car(i)
		car.input = f
		if state.phase != RaceState.Phase.COUNTDOWN:
			_combat_step(i, f, dt)
		_try_pickup(i)
		laps[i].update(car.global_position, _time)
		progress.append(laps[i].race_progress())
		lap_counts.append(laps[i].laps_completed)
		fxs[i].update(healths[i], dt)
	_draft_step(dt)
	state.tick(dt, progress, lap_counts)
	_audio_step()
	_update_huds()
	if state.phase == RaceState.Phase.DONE:
		if _done_timer < 0.0:
			_done_timer = 2.0
			_store_results()
		else:
			_done_timer -= dt
			if _done_timer <= 0.0 and get_node_or_null("/root/Session"):
				get_tree().change_scene_to_file("res://scenes/results.tscn")
				state = null


## > 0 = ahead
func _gap_to_player(i: int) -> float:
	var mine := laps[i].race_progress()
	var best := INF
	for h in human_indices:
		var g := mine - laps[h].race_progress()
		if absf(g) < absf(best):
			best = g
	return 0.0 if best == INF else best


func _update_huds() -> void:
	var cd := state.countdown_left() if state.phase == RaceState.Phase.COUNTDOWN else -state.time
	for k in human_indices.size():
		var i := human_indices[k]
		var lt := laps[i]
		huds[k].show_state(state.position_of(i), CAR_COUNT, lt.laps_completed + 1, RaceState.LAPS,
			lt.wrong_way, state.finished(i), cd, state.grace_left(), items[i], cannons[i].ready_fraction(),
			LuckyBox.ROLL_TIME - _roll_left[i] if _roll_left[i] > 0.0 else -1.0, charges[i])


func _reset_car(i: int) -> void:
	var curve := track.curve()
	var s: float = curve.nearest(cars[i].global_position, 60.0)["s"] - 3.0
	var others: Array[Vector3] = []
	for j in cars.size():
		if j != i and not healths[j].is_wrecked():
			others.append(cars[j].global_position)
	cars[i].linear_velocity = Vector3.ZERO
	cars[i].angular_velocity = Vector3.ZERO
	cars[i].global_transform = free_spot(curve, line, track.def, s, others)
	bots[i].reset_done()


## min distance of a respawn spot from other cars
const FREE_GAP := 3.0


static func free_spot(curve: TrackCurve, rline: RacingLine, def: TrackDef, s: float, others: Array) -> Transform3D:
	var best := rline.point_at(s)
	var best_s := s
	var best_gap := -1.0
	for back in [0.0, 5.0, 10.0, 15.0, 20.0]:
		for lat in [0.0, -1.8, 1.8]:
			var ss := curve.wrap_s(s - back)
			var lim := def.half_width_at(ss) - 1.0
			var p := curve.offset_point(ss, clampf(rline.lateral_at(ss) + lat, -lim, lim))
			var gap := INF
			for o: Vector3 in others:
				gap = minf(gap, Vector2(o.x - p.x, o.z - p.z).length())
			if gap >= FREE_GAP:
				return Transform3D(Basis.looking_at(curve.tangent_at(ss), Vector3.UP), p)
			if gap > best_gap:
				best_gap = gap
				best = p
				best_s = ss
	return Transform3D(Basis.looking_at(curve.tangent_at(best_s), Vector3.UP), best)


func _store_results() -> void:
	var results: Array[Dictionary] = []
	var place := 1
	for i in state.placing():
		var human := i in human_indices
		results.append({
			"name": car_name(i),
			"color": color_of(i),
			"position": place,
			"finished": state.finished(i),
			"is_human": human,
		})
		place += 1
	var session := get_node_or_null("/root/Session")
	if session:
		session.last_results = results
		if session.cup != null:
			var infos: Array[Dictionary] = []
			for i in CAR_COUNT:
				var human := i in human_indices
				infos.append({"name": car_name(i), "color": color_of(i), "is_human": human})
			session.cup.record(state.placing(), infos)


# ---------------------------------------------------------------- combat

func _setup_combat(seed: int) -> void:
	projectiles = Projectiles.new()
	add_child(projectiles)
	projectiles.setup(cars, can_hit, track.curve(), track.def.barrier_offset_at)
	projectiles.height_query = track.height_at_pos
	projectiles.hit.connect(_on_projectile_hit)
	pickups = PickupField.new()
	add_child(pickups)
	pickups.height_query = track.height_at_pos
	pickups.setup(track.curve(), track.def, seed, track.start_s)
	_box_rng.seed = seed + 1
	effects = ItemEffects.new()
	add_child(effects)
	effects.setup(cars, healths, projectiles, can_hit)
	effects.height_query = track.height_at_pos
	effects.surface_basis = track.road_basis
	effects.road_half_width = func(s: float) -> float: return track.def.half_width_at(s) + track.def.curb_width
	effects.damaged.connect(func(t: int, amount: float, spin: float, from: int) -> void:
		apply_damage(t, amount, spin, from))
	effects.slipped.connect(func(t: int) -> void: Audio.play_at("oil_slip", cars[t].global_position, -2.0))
	effects.curve = track.curve()
	effects.placing = func() -> Array[int]: return state.placing()
	effects.place_share = func(u: int) -> float:
		return float(state.position_of(u) - 1) / maxf(1.0, CAR_COUNT - 1.0)
	effects.splatted.connect(_on_splatted)
	effects.smoked.connect(_on_smoked)
	effects.splat_thrown.connect(_on_splat_thrown)
	effects.colors.assign(car_colors.map(func(c: int) -> Color: return CarModel.PALETTE[c]))
	_setup_obstacles(seed + 2)


func _setup_obstacles(seed: int) -> void:
	obstacles = Obstacles.new()
	add_child(obstacles)
	obstacles.height_query = track.height_at_pos
	var sight: Array[float] = []
	for i in CAR_COUNT:
		sight.append(0.0 if i in human_indices else float(BotDriver.SIGHT[bots[i].level]))
	obstacles.setup(track.def.world, track.curve(), track.def, line, track.start_s, cars, can_hit, sight, seed)
	obstacles.warned.connect(func(pos: Vector3) -> void: Audio.play_at("ram_light", pos, -4.0, 0.5))
	obstacles.hit.connect(func(t: int, kind: int) -> void:
		var pos := cars[t].global_position
		if kind == Obstacles.Kind.BOAR:
			Audio.play_at("ram_light", pos, -2.0, 2.2)
		elif kind == Obstacles.Kind.TUMBLEWEED:
			Audio.play_at("paint_hit", pos, -8.0, 1.6)
		elif kind == Obstacles.Kind.LAVA_ROCK:
			Audio.play_at("ram_heavy", pos, -6.0, 0.7))
	obstacles.cone_knocked.connect(func(pos: Vector3) -> void: Audio.play_at("ram_light", pos, -10.0, 1.8))


func color_of(i: int) -> Color:
	return CarModel.PALETTE[car_colors[i]]


func car_name(i: int) -> String:
	return roster.players[i]["name"] if i in human_indices else "Bot %s" % COLOR_NAMES[car_colors[i]]


func _settings_of(k: int) -> PlayerSettings:
	var p: Dictionary = roster.players[k]
	if not p.has("settings"):
		p["settings"] = PlayerSettings.new()
	return p["settings"]


## bots take the free ones in order
func _assign_colors(humans: int) -> void:
	car_colors.clear()
	var used: Array[int] = []
	for k in humans:
		var c := _settings_of(k).color
		while c in used:  # never two cars in one colour
			c = (c + 1) % CarModel.PALETTE.size()
		used.append(c)
		car_colors.append(c)
	var next := 0
	while car_colors.size() < CAR_COUNT:
		while next in used:
			next += 1
		used.append(next)
		car_colors.append(next)


## pause-menu choices, applied on resume
func _apply_views() -> void:
	if _split == null:
		return
	for k in human_indices.size():
		_split.set_chase(k, _settings_of(k).view == PlayerSettings.View.HINTEN)


func can_hit(i: int) -> bool:
	return not healths[i].is_wrecked() and healths[i].invulnerable <= 0.0


## the only place that damages cars
func apply_damage(i: int, amount: float, spin := 0.0, _from := -1, paint := false, stun := 0.0) -> void:
	if amount <= 0.0 or not can_hit(i):
		return
	var hp_before := healths[i].hp
	var wrecked := healths[i].damage(amount, paint)
	if healths[i].hp >= hp_before and not wrecked:
		return  # shield
	fxs[i].hit_flash()
	if spin > 0.0:
		cars[i].spin(spin)
	if stun > 0.0 and not wrecked:
		cars[i].stun(stun)
	if wrecked:
		Audio.play_at("wreck", cars[i].global_position)
		Audio.play_at("wreck_glass", cars[i].global_position, -4.0)
		fxs[i].shatter()
		cars[i].set_wrecked(true)
		cannons[i].cancel_burst()  # stop a half-fired burst


func _combat_step(i: int, f: InputFrame, dt: float) -> void:
	var car := cars[i]
	var shots := cannons[i].tick(dt, f.fire)
	if shots > 0:
		var fwd := -car.global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		Audio.play_at("paint_shot", car.global_position, -9.0, randf_range(0.92, 1.1))
		for k in shots:
			var dir := fwd.rotated(Vector3.UP, deg_to_rad(randf_range(-1.5, 1.5)))
			projectiles.fire(Projectiles.Kind.PAINT, i, car.global_position + fwd * 1.6 + Vector3(0, 0.6, 0), dir, color_of(i))
	# players press per shot; bots may hold
	var fresh := not _item_held[i] or (not (i in human_indices) and _item_wait[i] <= 0.0)
	if f.item and fresh and ready_item(i) >= 0:
		var it := items[i]
		if it == PickupField.Item.TRIPLE:
			charges[i] -= 1
			_item_wait[i] = TRIPLE_GAP
			if charges[i] <= 0:
				items[i] = -1
			it = PickupField.Item.ROCKET
		else:
			items[i] = -1
		effects.use(it, i)
		var snd: String = {PickupField.Item.OIL: "oil_drop",  # turbo: engine sound covers it
			PickupField.Item.GLOVE: "glove", PickupField.Item.ROCKET: "rocket_launch",
			PickupField.Item.SHIELD: "shield_on", PickupField.Item.SMOKE: "smoke_puff"}.get(it, "")
		if snd != "":
			Audio.play_at(snd, car.global_position)
		elif it == PickupField.Item.SPLAT:
			Audio.play_at("paint_shot", car.global_position, 0.0, 0.55)
	_item_held[i] = f.item


## skips the roulette
func give_item(i: int, it: int) -> void:
	items[i] = it
	charges[i] = TRIPLE_SHOTS if it == PickupField.Item.TRIPLE else 0
	_roll_left[i] = 0.0


## -1 while empty or rolling
func ready_item(i: int) -> int:
	return items[i] if _roll_left[i] <= 0.0 else -1


func _roll_step(i: int, dt: float) -> void:
	if _roll_left[i] <= 0.0:
		return
	_roll_left[i] = maxf(0.0, _roll_left[i] - dt)
	if _roll_left[i] <= 0.0 and i in human_indices:
		Audio.play_ui("pickup", -4.0)


func _try_pickup(i: int) -> void:
	if healths[i].is_wrecked():
		return
	var damaged := healths[i].hp < CarHealth.MAX
	var got := pickups.try_collect(cars[i].global_position, items[i] >= 0, damaged, cannons[i].is_full())
	var mine := i in human_indices  # only players hear their own pick-ups
	if got == PickupField.Item.WRENCH:
		healths[i].repair()
		if mine:
			Audio.play_ui("repair")
	elif got == PickupField.Item.AMMO:
		cannons[i].add_ammo(PaintCannon.pack_for(state.position_of(i), CAR_COUNT))
		if mine:
			Audio.play_ui("pickup", -6.0, 0.8)
	elif got == PickupField.Item.BOX:
		give_item(i, LuckyBox.roll(state.position_of(i), CAR_COUNT, _box_rng))
		_roll_left[i] = LuckyBox.ROLL_TIME


## players: grey fog; bots: wobble
func _on_smoked(t: int) -> void:
	var k := human_indices.find(t)
	if k >= 0:
		huds[k].smoke(_box_rng)
	else:
		bots[t].smoke(SmokeFog.HOLD + SmokeFog.FADE)


## players: paint on view; bots: slow down. Farther back thrower = more paint.
func _on_splatted(t: int, from: int) -> void:
	var strength := float(state.position_of(from) - 1) / maxf(1.0, CAR_COUNT - 1.0)
	var k := human_indices.find(t)
	if k >= 0:
		huds[k].splat(color_of(from), _box_rng, strength)  # plays its own sound per blob
	else:
		bots[t].splat(BotDriver.SPLAT_TIME * lerpf(0.6, 1.4, strength))
		Audio.play_at("paint_hit", cars[t].global_position, -2.0, 0.6)


## tells the thrower how many cars got paint
func _on_splat_thrown(user: int, hits: int) -> void:
	var k := human_indices.find(user)
	if k < 0:
		return
	if hits == 0:
		huds[k].notice("Kein Ziel getroffen")
	else:
		huds[k].notice("%d %s getroffen" % [hits, "Ziel" if hits == 1 else "Ziele"])


func _on_projectile_hit(target: int, kind: int, from: int) -> void:
	var pos := cars[target].global_position
	if kind == Projectiles.Kind.ROCKET:
		Audio.play_at("rocket_hit", pos)
		apply_damage(target, ROCKET_DAMAGE, 0.0, from, false, ROCKET_STUN)
	else:
		Audio.play_at("paint_hit", pos, -6.0, randf_range(0.9, 1.15))
		apply_damage(target, PaintCannon.DAMAGE, 0.0, from, true)


## the faster car of a pair reports the contact
func _on_rammed(other: CarController, impact: float, rammer: int) -> void:
	var hit := cars.find(other)
	if hit < 0:
		return
	var open := can_hit(hit) and not healths[hit].shield
	var d := RamRules.split(impact, cars[rammer].boost_time_left() > 0.0, open)
	if impact >= RamRules.MIN_IMPACT:
		Audio.play_at("ram_heavy" if impact >= 12.0 else "ram_light", cars[rammer].global_position,
			lerpf(-2.0, 6.0, clampf(impact / 20.0, 0.0, 1.0)))  # ram files are quiet
	apply_damage(hit, d.x, 0.0, rammer)
	apply_damage(rammer, d.y, 0.0, hit)


## close behind another car = a little faster
func _draft_step(dt: float) -> void:
	var fwds: Array[Vector3] = []
	var speeds: Array[float] = []
	for c in cars:
		var f := -c.global_transform.basis.z
		f.y = 0.0
		fwds.append(f.normalized())
		speeds.append(c.forward_speed())
	for i in cars.size():
		var wake := false
		if not healths[i].is_wrecked():
			for j in cars.size():
				if j != i and not healths[j].is_wrecked() and Slipstream.in_wake(cars[i].global_position, fwds[i], speeds[i],
						cars[j].global_position, fwds[j], speeds[j]):
					wake = true
					break
		cars[i].draft = Slipstream.step(cars[i].draft, wake, dt)


func _respawn(i: int) -> void:
	_reset_car(i)
	cars[i].set_wrecked(false)


# ---------------------------------------------------------------- audio

func _setup_audio() -> void:
	Audio.play_music(track.def.music)
	for k in human_indices.size():
		var es := EngineSound.new()
		add_child(es)
		es.setup(cars[human_indices[k]], human_indices.size())
	for i in CAR_COUNT:
		if i not in human_indices:
			var bs := EngineSound.new()
			add_child(bs)
			bs.setup_bot(cars[i])
	for i in CAR_COUNT:
		_finish_seen.append(false)


func _audio_step() -> void:
	var ls: Array[Vector3] = []
	for h in human_indices:
		ls.append(cars[h].global_position)
	Audio.listeners = ls
	if state.phase == RaceState.Phase.COUNTDOWN:
		var c := ceili(state.countdown_left())
		if c != _last_countdown and c > 0:
			_last_countdown = c
			Audio.play_ui("countdown_beep")
	elif _last_countdown > 0:
		_last_countdown = 0
		Audio.play_ui("countdown_go")
	for h in human_indices:
		if state.finished(h) and not _finish_seen[h]:
			_finish_seen[h] = true
			Audio.play_ui("finish")
		if not _final_lap_music and laps[h].laps_completed >= RaceState.LAPS - 1 and not state.finished(h):
			_final_lap_music = true
			if track.def.music_final_lap != "":
				Audio.play_music(track.def.music_final_lap)
			else:
				Audio.play_music(track.def.music, Audio.FINAL_LAP_PITCH)
