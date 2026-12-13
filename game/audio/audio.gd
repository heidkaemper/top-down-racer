extends Node
## Autoload "Audio": music, menu sounds, distance-faded world sounds

const VOICES := 24
const MUSIC_DB := -13.0
const FADE := 0.8
## final-lap tempo for tracks without own final-lap music
const FINAL_LAP_PITCH := 1.07

## player car positions, set by the race; empty = full volume
var listeners: Array[Vector3] = []

var _streams := {}
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_name := ""
var _music_pitch := 1.0
var _music_current: AudioStreamPlayer
var _music_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus("Music")
	_ensure_bus("SFX")
	# many cars, shots and squeals at once must never clip
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, limiter)
	for k in AudioCatalog.SFX:
		_streams[k] = load(AudioCatalog.SFX[k])
	for k in AudioCatalog.MUSIC:
		var m: AudioStream = load(AudioCatalog.MUSIC[k])
		if m is AudioStreamOggVorbis or m is AudioStreamMP3:
			m.loop = true
		_streams["music_" + k] = m
	for k in ["engine", "drift"]:
		_make_loop(_streams[k])
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_voices.append(p)
	_music_a = _music_player()
	_music_b = _music_player()


func stream(sound: String) -> AudioStream:
	return _streams.get(sound)


func play_ui(sound: String, volume_db := 0.0, pitch := 1.0) -> void:
	_play(sound, volume_db, pitch)


## fades with distance to the nearest player car
func play_at(sound: String, pos: Vector3, volume_db := 0.0, pitch := 1.0) -> void:
	var v := AudioCatalog.volume_for_distance(listener_distance(pos))
	if v <= -60.0:
		return
	_play(sound, volume_db + v, pitch)


## ground distance; 0 without cars
func listener_distance(pos: Vector3) -> float:
	if listeners.is_empty():
		return 0.0
	var d := INF
	for l in listeners:
		d = minf(d, Vector2(l.x - pos.x, l.z - pos.z).length())
	return d


## same piece with another pitch only changes the tempo
## unknown piece: race music
func play_music(track: String, pitch := 1.0) -> void:
	if not _streams.has("music_" + track):
		track = "race"
	if track == _music_name:
		if not is_equal_approx(pitch, _music_pitch) and _music_current:
			_music_pitch = pitch
			_music_current.pitch_scale = pitch
		return
	_music_name = track
	_music_pitch = pitch
	var old := _music_current if _music_current and _music_current.playing else null
	var new_p := _music_b if _music_current == _music_a else _music_a
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()  # a pending stop() must not hit the reused player
	if old == null:
		for p in music_players():
			p.stop()
	new_p.stream = _streams["music_" + track]
	new_p.pitch_scale = pitch
	new_p.volume_db = -40.0
	new_p.play()
	_music_current = new_p
	var tw := create_tween()
	_music_tween = tw
	tw.set_parallel(true)
	tw.tween_property(new_p, "volume_db", MUSIC_DB + AudioCatalog.MUSIC_GAIN.get(track, 0.0), FADE)
	if old:
		tw.tween_property(old, "volume_db", -40.0, FADE)
		tw.chain().tween_callback(old.stop)


func music_players() -> Array[AudioStreamPlayer]:
	return [_music_a, _music_b]


## also while fading in
func current_music_player() -> AudioStreamPlayer:
	return _music_current


func stop_music() -> void:
	_music_name = ""
	_music_current = null
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	_music_a.stop()
	_music_b.stop()


func _play(sound: String, volume_db: float, pitch: float) -> void:
	var s: AudioStream = _streams.get(sound)
	if s == null:
		push_warning("unknown sound " + sound)
		return
	var p := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()


func _music_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Music"
	add_child(p)
	return p


## WAV loops are set in .import (edit/loop_mode=2)
func _make_loop(s: AudioStream) -> void:
	if s is AudioStreamOggVorbis:
		s.loop = true


func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, "Master")
