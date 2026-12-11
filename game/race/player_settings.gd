class_name PlayerSettings
extends RefCounted
## per-player colour, camera, assist; saved per slot

enum View { OBEN, HINTEN }

const VIEW_NAMES := ["Von oben", "Von hinten"]

## index into CarModel.PALETTE
var color := 0
var view := View.OBEN
var assist := false


static func load_slot(path: String, slot: int) -> PlayerSettings:
	var s := PlayerSettings.new()
	s.color = slot
	if path == "":
		return s
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return s
	var sec := "spieler_%d" % (slot + 1)
	s.color = clampi(int(cfg.get_value(sec, "color", slot)), 0, CarModel.PALETTE.size() - 1)
	s.view = clampi(int(cfg.get_value(sec, "view", 0)), 0, 1) as View
	s.assist = bool(cfg.get_value(sec, "assist", false))
	return s


func save_slot(path: String, slot: int) -> void:
	if path == "":
		return
	var cfg := ConfigFile.new()
	cfg.load(path)  # keep the other slots
	var sec := "spieler_%d" % (slot + 1)
	for old in ["steer_mode", "sensitivity"]:  # removed options
		if cfg.has_section_key(sec, old):
			cfg.erase_section_key(sec, old)
	cfg.set_value(sec, "color", color)
	cfg.set_value(sec, "view", view)
	cfg.set_value(sec, "assist", assist)
	cfg.save(path)
