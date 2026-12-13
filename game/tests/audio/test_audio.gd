extends TestCase


func test_all_sounds_load() -> void:
	for k in AudioCatalog.SFX:
		assert_true(load(AudioCatalog.SFX[k]) is AudioStream, "sound %s" % k)
	for k in AudioCatalog.MUSIC:
		assert_true(load(AudioCatalog.MUSIC[k]) is AudioStream, "music %s" % k)


func test_volume_falls_off_with_distance() -> void:
	assert_almost(AudioCatalog.volume_for_distance(5.0), 0.0, 0.01, "close = full volume")
	assert_true(AudioCatalog.volume_for_distance(40.0) < -1.0, "farther = quieter")
	assert_true(AudioCatalog.volume_for_distance(100.0) <= -60.0, "far away = silent")


func test_engine_revs_up_within_a_gear() -> void:
	assert_true(EngineSound.rpm_for(0.6, 1.0) > EngineSound.rpm_for(0.56, 1.0), "faster in the same gear = higher")
	assert_true(EngineSound.rpm_for(-0.3, 0.0) > 0.3, "reverse still sounds like an engine")


func test_engine_drops_on_gear_shift() -> void:
	var g := EngineSound.GEAR_SPAN
	assert_true(EngineSound.rpm_for(g - 0.01, 1.0) > EngineSound.rpm_for(g + 0.01, 1.0) + 0.3, "shifting up drops the revs")


func test_engine_reacts_to_throttle_drift_and_turbo() -> void:
	var cruise := EngineSound.rpm_for(1.0, 1.0)
	assert_true(EngineSound.rpm_for(1.0, 0.0) < cruise, "off the gas = lower")
	assert_true(EngineSound.rpm_for(1.0, 1.0, 0.0, true) > cruise, "drifting revs up")
	assert_true(EngineSound.rpm_for(1.0, 1.0, 1.0, true) > EngineSound.rpm_for(1.0, 1.0, 0.0, true), "charging the mini-turbo revs higher")
	assert_true(EngineSound.rpm_for(1.0, 1.0, 0.0, false, true) > cruise, "turbo howls")
	assert_true(EngineSound.rpm_for(1.0, 1.0, 0.0, false, false, 1.0) < cruise, "hard steering loads the engine")


func test_listener_distance_uses_nearest_player_car() -> void:
	var old := Audio.listeners
	Audio.listeners = [Vector3(0, 0, 0), Vector3(30, 0, 0)]
	assert_almost(Audio.listener_distance(Vector3(26, 5, 0)), 4.0, 0.01, "nearest car, height ignored")
	Audio.listeners = []
	assert_almost(Audio.listener_distance(Vector3(99, 0, 0)), 0.0, 0.01, "no cars = right here")
	Audio.listeners = old


func test_bot_engine_fades_with_distance() -> void:
	assert_true(EngineSound.bot_volume(5.0) > EngineSound.bot_volume(15.0) + 3.0, "near bots are clearly louder")
	assert_true(EngineSound.bot_volume(5.0) < EngineSound.own_volume(1), "a bot is quieter than your own car")
	assert_true(EngineSound.bot_volume(40.0) <= -60.0, "far bots are silent")


func test_engine_gets_brighter_at_high_revs() -> void:
	var low := EngineSound.layer_mix(0.4)
	var high := EngineSound.layer_mix(1.0)
	assert_true(high.y > low.y, "more of the bright layer at high revs")
	assert_true(high.x < low.x, "less of the deep layer at high revs")
	assert_true(high.x > 0.0, "the deep layer never vanishes")


func test_gears_count_up_with_speed() -> void:
	assert_eq(EngineSound.gear_for(0.1), 0)
	assert_eq(EngineSound.gear_for(EngineSound.GEAR_SPAN + 0.01), 1)
	assert_eq(EngineSound.gear_for(1.4), EngineSound.GEARS - 1)


func test_tyres_squeal_only_in_tight_corners() -> void:
	assert_almost(EngineSound.squeal_for(6.0), 0.0, 0.001, "normal corner: quiet")
	assert_true(EngineSound.squeal_for(20.0) > 0.0, "tight corner: squeal")
	assert_almost(EngineSound.squeal_for(100.0), 1.0, 0.001, "very tight: full squeal")


func test_master_bus_has_a_limiter() -> void:
	var found := false
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter:
			found = true
	assert_true(found, "many sounds at once must not clip")


func test_menu_music_replaces_race_music() -> void:
	var fade := func() -> void: await Audio.get_tree().create_timer(Audio.FADE + 0.3).timeout
	Audio.play_music("menu")
	await fade.call()
	Audio.play_music("forest")
	await fade.call()
	Audio.play_music("menu")
	await fade.call()
	var playing := 0
	for p in Audio.music_players():
		if p.playing:
			playing += 1
	assert_eq(playing, 1, "only the menu music is left after the fade")
	Audio.stop_music()


func test_final_lap_changes_the_tempo_in_place() -> void:
	Audio.play_music("forest")
	Audio.play_music("forest", Audio.FINAL_LAP_PITCH)
	assert_almost(Audio.current_music_player().pitch_scale, Audio.FINAL_LAP_PITCH, 0.001, "final lap faster")
	Audio.play_music("menu")
	assert_almost(Audio.current_music_player().pitch_scale, 1.0, 0.001, "menu plays at normal speed")
	Audio.stop_music()


func test_unknown_music_falls_back_to_race() -> void:
	Audio.play_music("no_such_piece")
	var playing := 0
	for p in Audio.music_players():
		if p.playing and p.stream == Audio._streams["music_race"]:
			playing += 1
	assert_eq(playing, 1, "race music instead")
	Audio.stop_music()
