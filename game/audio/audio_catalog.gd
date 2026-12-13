class_name AudioCatalog
extends RefCounted
## All sounds and music (licences: CREDITS.md)

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"

const SFX := {
	"engine": SFX_DIR + "engine_low.wav",
	"engine_high": SFX_DIR + "engine_high.wav",
	"drift": SFX_DIR + "tire_squeal.wav",
	"countdown_beep": SFX_DIR + "countdown_beep.wav",
	"countdown_go": SFX_DIR + "countdown_go.wav",
	"paint_shot": SFX_DIR + "paint_shot.wav",
	"paint_hit": SFX_DIR + "paint_hit.ogg",
	"ram_light": SFX_DIR + "ram_light.ogg",
	"ram_heavy": SFX_DIR + "ram_heavy.ogg",
	"wreck": SFX_DIR + "wreck.ogg",
	"wreck_glass": SFX_DIR + "wreck_glass.ogg",
	"rocket_launch": SFX_DIR + "rocket_launch.ogg",
	"rocket_hit": SFX_DIR + "rocket_hit.ogg",
	"turbo": SFX_DIR + "turbo.ogg",
	"shield_on": SFX_DIR + "shield_on.ogg",
	"shield_pop": SFX_DIR + "shield_pop.ogg",
	"glove": SFX_DIR + "glove.ogg",
	"oil_drop": SFX_DIR + "oil_drop.ogg",
	"oil_slip": SFX_DIR + "oil_slip.wav",
	"smoke_puff": SFX_DIR + "smoke_puff.wav",
	"pickup": SFX_DIR + "pickup.ogg",
	"repair": SFX_DIR + "repair.ogg",
	"finish": SFX_DIR + "finish.ogg",
	"join": SFX_DIR + "join.ogg",
	"ui_move": SFX_DIR + "ui_move.ogg",
	"ui_confirm": SFX_DIR + "ui_confirm.ogg",
	"ui_back": SFX_DIR + "ui_back.ogg",
	"pause_open": SFX_DIR + "pause_open.ogg",
	"pause_close": SFX_DIR + "pause_close.ogg",
}

const MUSIC := {
	"menu": MUSIC_DIR + "menu.ogg",
	"race": MUSIC_DIR + "race.ogg",
	"race_final_lap": MUSIC_DIR + "race_final_lap.ogg",
	"forest": MUSIC_DIR + "forest.ogg",
	"desert": MUSIC_DIR + "desert.mp3",
	"volcano": MUSIC_DIR + "volcano.ogg",
}

## per-piece dB correction
const MUSIC_GAIN := {"forest": -2.0, "volcano": -1.0}

## full volume up to HEAR_FULL, silent from HEAR_MAX
const HEAR_FULL := 15.0
const HEAR_MAX := 60.0


static func volume_for_distance(d: float) -> float:
	if d <= HEAR_FULL:
		return 0.0
	if d >= HEAR_MAX:
		return -80.0
	return linear_to_db(1.0 - (d - HEAR_FULL) / (HEAR_MAX - HEAR_FULL))
