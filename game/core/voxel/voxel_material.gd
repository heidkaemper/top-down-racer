class_name VoxelMaterial
extends RefCounted
## Shared voxel materials per (voxel size, space).

static var _cache := {}


static func get_shared(voxel_size := 0.33, world_space := true) -> ShaderMaterial:
	var key := "%f_%s" % [voxel_size, world_space]
	if not _cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://core/voxel/voxel.gdshader")
		m.set_shader_parameter("voxel_size", voxel_size)
		m.set_shader_parameter("world_space", world_space)
		_cache[key] = m
	return _cache[key]
