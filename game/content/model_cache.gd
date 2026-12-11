class_name ModelCache
## Builds each voxel model once per key; returns copies sharing meshes

static var _protos := {}


static func get_or_build(key: String, build: Callable) -> Node3D:
	if not _protos.has(key):
		_protos[key] = build.call()
	return _protos[key].duplicate()


## on quit, so nothing leaks
static func clear() -> void:
	for k in _protos:
		_protos[k].free()
	_protos.clear()
