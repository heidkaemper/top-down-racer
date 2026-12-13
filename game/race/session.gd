extends Node
## autoload: players, bots, track, results; F11 fullscreen

var roster := JoinRoster.new()

const PLAYERS_CFG := "user://players.cfg"
var bot_level: BotDriver.Level = BotDriver.Level.MITTEL
var speed_class := SpeedClass.DEFAULT
var track_path := "res://tracks/racetrack.tscn"
## {name, color, position, finished, is_human}
var last_results: Array[Dictionary] = []

const LEVEL_NAMES := ["Leicht", "Mittel", "Schwer"]
const TRACKS := [
	{"name": "Rennstrecke", "path": "res://tracks/racetrack.tscn"},
	{"name": "Wald", "path": "res://tracks/forest.tscn"},
	{"name": "Wüste", "path": "res://tracks/desert.tscn"},
	{"name": "Vulkan", "path": "res://tracks/volcano.tscn"},
]

var track_index := 0


func _init() -> void:
	roster.settings_path = PLAYERS_CFG


## "-- --windowed" keeps a window
func _ready() -> void:
	if DisplayServer.get_name() != "headless" and not "--windowed" in OS.get_cmdline_user_args():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _exit_tree() -> void:
	ModelCache.clear()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F11:
		DisplayServer.window_set_mode(toggled_mode(DisplayServer.window_get_mode()))
		get_viewport().set_input_as_handled()


static func toggled_mode(mode: DisplayServer.WindowMode) -> DisplayServer.WindowMode:
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		return DisplayServer.WINDOW_MODE_WINDOWED
	return DisplayServer.WINDOW_MODE_FULLSCREEN


## wraps around
func select_track(i: int) -> void:
	track_index = posmod(i, TRACKS.size())
	track_path = TRACKS[track_index]["path"]


# ---------------------------------------------------------------- cup

## null in single-race mode
var cup: Cup = null
## start screen set to "Cup"
var cup_mode := false
var _single_track := 0


func start_cup() -> void:
	_single_track = track_index
	cup = Cup.new()
	track_path = TRACKS[cup.track_index()]["path"]


func next_cup_race() -> void:
	cup.advance()
	track_path = TRACKS[cup.track_index()]["path"]


func end_cup() -> void:
	if cup != null:
		cup = null
		select_track(_single_track)
