extends SceneTree
## Usage: godot --headless --path game -s res://tools/build_tracks.gd [-- --track=racetrack]

const TRACKS := ["racetrack", "forest", "desert", "volcano"]


func _initialize() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--track="):
			only = a.substr(8)
	for name in TRACKS:
		if only != "" and name != only:
			continue
		_bake(name)
	quit(0)


func _bake(track_name: String) -> void:
	var t0 := Time.get_ticks_msec()
	var def: TrackDef = load("res://tracks/%s_def.tres" % track_name)
	var rt := TrackBuilder.build(def, true)
	var dir := "res://tracks/generated/%s" % track_name
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	for f in DirAccess.get_files_at(dir):  # old bakes
		if f.ends_with(".res"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("%s/%s" % [dir, f]))
	# separate binary resources keep the scene file small
	var i := 0
	var voxels := 0
	for n in _all(rt):
		if n is MeshInstance3D and n.mesh is ArrayMesh:
			var path := "%s/%s_%d.res" % [dir, String(n.name).to_snake_case(), i]
			ResourceSaver.save(n.mesh, path, ResourceSaver.FLAG_COMPRESS)
			n.mesh.take_over_path(path)
			i += 1
	var packed := PackedScene.new()
	var err := packed.pack(rt)
	if err == OK:
		err = ResourceSaver.save(packed, "res://tracks/%s.tscn" % track_name)
	print("built %s: length=%.1f checkpoints=%d meshes=%d err=%d time=%.1fs" % [
		track_name, rt.curve().length, rt.checkpoint_s.size(), i, err, (Time.get_ticks_msec() - t0) / 1000.0])
	rt.free()


func _all(n: Node) -> Array:
	var out := [n]
	for c in n.get_children():
		out.append_array(_all(c))
	return out
