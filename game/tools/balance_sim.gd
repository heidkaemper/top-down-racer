extends SceneTree
## Usage: godot --headless --path game --fixed-fps 60 -s res://tools/balance_sim.gd -- --seconds=60 --seed=1 [--track=forest]

var scene: Node
var frame := 0
var seconds := 60.0
var wrecks := 0
var was: Array[bool] = []
var damage_5s := -1.0
var src := {"paint": 0.0, "rocket": 0.0, "ram": 0.0, "items": 0.0}
## alive, < 1.5 units/s for 3 s in a row
var slow_frames: Array[int] = []
var stuck_at: Array[Vector2i] = []  # (s, second)
## car 0 (the "player"): place changes, overtakes, cars within FIGHT units
const FIGHT := 15.0
var last_place: Array[int] = []
var player_changes := 0
var field_changes := 0
var fight_frames := 0
var race_frames := 0
var gap_ahead_sum := 0.0
var gap_ahead_n := 0
## same, only while car 0 is 2nd or 3rd
var mid_frames := 0
var mid_fight := 0
var mid_gap_sum := 0.0
var mid_changes := 0
var player_pace := -1.0
var place_sum := 0
var obstacle_hits := {"boar": 0, "tumbleweed": 0, "cone": 0, "lava_rock": 0}
var oil_sum := 0
var oil_max := 0
var had_item: Array[int] = []
var got := {"chase": 0, "chase_rocket": 0, "back": 0, "back_turbo": 0}
## fired (with / without target), hits
var rockets := {"fired": 0, "aimed": 0, "hit": 0}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seconds="):
			seconds = float(a.substr(10))
		elif a.begins_with("--player-pace="):
			player_pace = float(a.substr(14))
		elif a.begins_with("--seed="):
			seed(int(a.substr(7)))
	scene = load("res://scenes/race.tscn").instantiate()
	var r := JoinRoster.new()
	r.join(DeviceRef.joypad(100))
	scene.roster = r
	scene._autodrive = true
	root.add_child(scene)
	for i in scene.CAR_COUNT:
		was.append(false)
		slow_frames.append(0)
	physics_frame.connect(_tick)
	_hook.call_deferred()


func _hook() -> void:
	if player_pace > 0.0:
		scene.bots[0].pace = player_pace
	scene.projectiles.hit.connect(func(t: int, k: int, _f: int) -> void:
		if scene.can_hit(t):
			if k == Projectiles.Kind.ROCKET:
				rockets["hit"] += 1
				src["rocket"] += scene.ROCKET_DAMAGE
			else:
				src["paint"] += PaintCannon.DAMAGE)
	scene.projectiles.fired.connect(func(k: int, _f: int, t: int) -> void:
		if k == Projectiles.Kind.ROCKET:
			rockets["fired"] += 1
			rockets["aimed"] += 1 if t >= 0 else 0)
	scene.obstacles.hit.connect(func(_t: int, k: int) -> void:
		obstacle_hits[{Obstacles.Kind.BOAR: "boar", Obstacles.Kind.LAVA_ROCK: "lava_rock"}.get(k, "tumbleweed")] += 1)
	scene.obstacles.cone_knocked.connect(func(_p: Vector3) -> void: obstacle_hits["cone"] += 1)
	scene.effects.damaged.connect(func(_t: int, a: float, _s: float, _f: int) -> void: src["items"] += a)
	for i in scene.CAR_COUNT:
		scene.cars[i].rammed.connect(func(o: CarController, imp: float) -> void:
			var d := RamRules.damage(imp, scene.cars[i].boost_time_left() > 0.0)
			src["ram"] += d.x + d.y)


func _tick() -> void:
	frame += 1
	var t := frame / 60.0 - RaceState.COUNTDOWN
	for i in scene.CAR_COUNT:
		var w: bool = scene.healths[i].is_wrecked()
		if w and not was[i]:
			wrecks += 1
		was[i] = w
		var car: CarController = scene.cars[i]
		if t > 1.0 and not w and car.linear_velocity.length() < 1.5:
			slow_frames[i] += 1
			if slow_frames[i] == 180:
				stuck_at.append(Vector2i(int(scene.track.curve().nearest(car.global_position)["s"]), int(t)))
		else:
			slow_frames[i] = 0
	if t > 0.0:
		_action()
		_items()
	if t >= 5.0 and damage_5s < 0.0:
		damage_5s = 0.0
		for h in scene.healths:
			damage_5s += CarHealth.MAX - h.hp
	if t >= seconds:
		print("BALANCE seconds=%d wrecks=%d wrecks_per_car_per_min=%.2f damage_first_5s=%.0f sources=%s" % [seconds, wrecks, wrecks / 8.0 / (seconds / 60.0), damage_5s, str(src)])
		var laps := []
		for l in scene.laps:
			laps.append(snappedf(l.race_progress() / scene.track.curve().length, 0.01))
		var mins := seconds / 60.0
		print("ACTION mean_place=%.1f player_place_changes_per_min=%.1f overtakes_per_min=%.1f fight_share=%.2f mean_gap_ahead=%.1f" % [
			float(place_sum) / maxi(race_frames, 1), player_changes / mins, field_changes / 2.0 / mins, float(fight_frames) / maxi(race_frames, 1),
			gap_ahead_sum / maxi(gap_ahead_n, 1)])
		print("MIDFIELD seconds_on_p2_p3=%.0f place_changes_per_min=%.1f fight_share=%.2f mean_gap_ahead=%.1f" % [
			mid_frames / 60.0, mid_changes / maxf(mid_frames / 3600.0, 0.01), float(mid_fight) / maxi(mid_frames, 1),
			mid_gap_sum / maxi(mid_frames, 1)])
		print("OBSTACLES boar_hits_per_min=%.1f tumbleweed_hits_per_min=%.1f cones_knocked_per_min=%.1f lava_rock_hits_per_min=%.1f" % [
			obstacle_hits["boar"] / mins, obstacle_hits["tumbleweed"] / mins, obstacle_hits["cone"] / mins, obstacle_hits["lava_rock"] / mins])
		print("ITEMS oil_mean=%.1f oil_max=%d rocket_share_p2_4=%.2f turbo_share_back=%.2f" % [
			float(oil_sum) / maxi(race_frames, 1), oil_max, float(got["chase_rocket"]) / maxi(got["chase"], 1),
			float(got["back_turbo"]) / maxi(got["back"], 1)])
		print("ROCKETS fired=%d aimed=%d hit=%d hit_share=%.2f" % [rockets["fired"], rockets["aimed"], rockets["hit"],
			float(rockets["hit"]) / maxi(rockets["fired"], 1)])
		print("STUCK events=%d per_car_per_min=%.2f at_s=%s laps=%s" % [stuck_at.size(), stuck_at.size() / 8.0 / (seconds / 60.0), str(stuck_at), str(laps)])
		var mp: AudioStreamPlayer = root.get_node("/root/Audio").current_music_player()
		print("MUSIC %s pitch=%.2f finished=%d" % [mp.stream.resource_path.get_file() if mp else "-", mp.pitch_scale if mp else 0.0,
			scene.cars.size() - scene.laps.filter(func(l: LapTracker) -> bool: return l.laps_completed < RaceState.LAPS).size()])
		quit()


func _action() -> void:
	var st: RaceState = scene.state
	var places: Array[int] = []
	for i in scene.CAR_COUNT:
		places.append(st.position_of(i))
	if not last_place.is_empty():
		for i in scene.CAR_COUNT:
			if places[i] != last_place[i]:
				field_changes += 1
				if i == 0:
					player_changes += 1
					if last_place[0] in [2, 3]:
						mid_changes += 1
	last_place = places
	if st.finished(0):
		return
	race_frames += 1
	place_sum += places[0]
	var mine: float = scene.laps[0].race_progress()
	var near := false
	var ahead := INF
	for j in range(1, scene.CAR_COUNT):
		var d: float = scene.laps[j].race_progress() - mine
		if absf(d) <= FIGHT:
			near = true
		if d > 0.0:
			ahead = minf(ahead, d)
	if near:
		fight_frames += 1
	if ahead < INF:
		gap_ahead_sum += ahead
		gap_ahead_n += 1
	if places[0] in [2, 3]:
		mid_frames += 1
		if near:
			mid_fight += 1
		mid_gap_sum += ahead


## oil on track, box loot for chasers and back
func _items() -> void:
	var n: int = scene.effects.hazard_count()
	oil_sum += n
	oil_max = maxi(oil_max, n)
	if had_item.is_empty():
		for i in scene.CAR_COUNT:
			had_item.append(-1)
	for i in scene.CAR_COUNT:
		var it: int = scene.items[i]
		if it >= 0 and had_item[i] < 0:
			var place: int = scene.state.position_of(i)
			match LuckyBox.band(place, scene.CAR_COUNT):
				1:
					got["chase"] += 1
					if it == PickupField.Item.ROCKET:
						got["chase_rocket"] += 1
				3:
					got["back"] += 1
					if it == PickupField.Item.TURBO:
						got["back_turbo"] += 1
		had_item[i] = it
