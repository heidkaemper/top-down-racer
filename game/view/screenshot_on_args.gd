class_name ScreenshotOnArgs
extends Node
## Args: --screenshot=<path> --frames=<n> [--shot-scene=<name>]: saves a PNG and quits.

var _path := ""
var _frames := 0
var _count := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--screenshot="):
			_path = a.substr(13)
		elif a.begins_with("--frames="):
			_frames = int(a.substr(9))
		elif a.begins_with("--shot-scene="):
			# e.g. results after a whole race
			var scene := get_tree().current_scene
			if scene and scene.scene_file_path.get_file().get_basename() != a.substr(13):
				set_process(false)
				return
	if _path == "":
		set_process(false)
	elif _frames <= 0:
		_frames = 120


func _process(_delta: float) -> void:
	_count += 1
	if _count < _frames:
		return
	var img := get_viewport().get_texture().get_image()
	img.save_png(_path)
	print("SCREENSHOT %s" % _path)
	get_tree().quit()
