extends SceneTree
## Runs res://tests/**/test_*.gd. Args: -- --filter=<file name part>

var _passed := 0
var _failed := 0
var _catcher := ErrorCatcher.new()


## engine/script errors (not warnings) fail the test
class ErrorCatcher extends Logger:
	var errors: Array[String] = []

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_WARNING:
			return
		errors.append("%s (%s:%d)" % [rationale if rationale != "" else code, file.get_file(), line])

	func _log_message(_message: String, _error: bool) -> void:
		pass


func _initialize() -> void:
	OS.add_logger(_catcher)
	_run.call_deferred()


func _run() -> void:
	var filter := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--filter="):
			filter = arg.substr(9)
	var files: Array[String] = []
	_collect("res://tests", files)
	files.sort()
	for path in files:
		if filter != "" and not path.get_file().contains(filter):
			continue
		var script: GDScript = load(path)
		if script == null or not script.can_instantiate():
			_failed += 1
			print("FAIL %s: could not load" % path)
			continue
		for m in script.get_script_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			_catcher.errors.clear()
			var t: TestCase = script.new()
			t.tree = self
			await t.call(name)
			t.cleanup()
			await process_frame
			var label := "%s::%s" % [path.get_file().get_basename(), name]
			for e in _catcher.errors:
				t.failures.append("error: " + e)
			if t.failures.is_empty():
				_passed += 1
				print("PASS %s" % label)
			else:
				_failed += 1
				print("FAIL %s: %s" % [label, "; ".join(t.failures)])
	print("%d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _collect(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_collect(dir_path.path_join(sub), out)
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd") and f != "test_case.gd":
			out.append(dir_path.path_join(f))
