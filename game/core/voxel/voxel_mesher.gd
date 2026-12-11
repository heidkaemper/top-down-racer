class_name VoxelMesher
extends RefCounted
## VoxelGrid -> ArrayMesh: face culling, baked AO, greedy quads.

const AO_LEVELS := [0.5, 0.68, 0.84, 1.0]
const SIDE_SHADE := 0.92

const _AXES := [Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1)]


static func build(grid: VoxelGrid, region := AABB(), skip_bottom := true) -> ArrayMesh:
	var keys: Array = []
	if region.size == Vector3.ZERO:
		keys = grid.cells.keys()
	else:
		for p: Vector3i in grid.cells:
			if region.has_point(grid.center_of(p)):
				keys.append(p)
	return build_keys(grid, keys, skip_bottom)


static func build_keys(grid: VoxelGrid, keys: Array, skip_bottom := true) -> ArrayMesh:
	var cells := grid.cells
	# masks[dir_index][slice] = { Vector2i(u, w): [color, ao0, ao1, ao2, ao3] }
	var masks := []
	for i in 6:
		masks.append({})
	for p: Vector3i in keys:
		var col: Color = cells[p]
		for d in 3:
			for si in 2:
				var s := 1 if si == 0 else -1
				if skip_bottom and d == 1 and s == -1:
					continue
				var f: Vector3i = p + _AXES[d] * s
				if cells.has(f):
					continue
				var u := (d + 1) % 3
				var w := (d + 2) % 3
				var ao := PackedInt32Array()
				for corner in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var su := 1 if corner.x == 1 else -1
					var sw := 1 if corner.y == 1 else -1
					var a: Vector3i = f + _AXES[u] * su
					var b: Vector3i = f + _AXES[w] * sw
					var c: Vector3i = a + _AXES[w] * sw
					var s1 := 1 if cells.has(a) else 0
					var s2 := 1 if cells.has(b) else 0
					var sc := 1 if cells.has(c) else 0
					ao.append(0 if (s1 == 1 and s2 == 1) else 3 - (s1 + s2 + sc))
				var dir_index := d * 2 + si
				var slice := p[d]
				if not masks[dir_index].has(slice):
					masks[dir_index][slice] = {}
				masks[dir_index][slice][Vector2i(p[u], p[w])] = [col, ao]

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var vs := grid.voxel_size
	for dir_index in 6:
		var d := dir_index / 2
		var s := 1 if dir_index % 2 == 0 else -1
		var u := (d + 1) % 3
		var w := (d + 2) % 3
		var normal := Vector3(_AXES[d] * s)
		var shade := 1.0 if (d == 1 and s == 1) else SIDE_SHADE
		for slice in masks[dir_index]:
			var mask: Dictionary = masks[dir_index][slice]
			var keys2 := mask.keys()
			keys2.sort()
			var done := {}
			for k: Vector2i in keys2:
				if done.has(k):
					continue
				var entry: Array = mask[k]
				var col: Color = entry[0]
				var ao: PackedInt32Array = entry[1]
				var size := Vector2i(1, 1)
				if _all_lit(ao):
					# grow along u, then along w
					while _mergeable(mask, done, Vector2i(k.x + size.x, k.y), col):
						size.x += 1
					var grow := true
					while grow:
						for du in size.x:
							if not _mergeable(mask, done, Vector2i(k.x + du, k.y + size.y), col):
								grow = false
								break
						if grow:
							size.y += 1
				for du in size.x:
					for dw in size.y:
						done[Vector2i(k.x + du, k.y + dw)] = true
				_emit_quad(verts, normals, colors, indices, d, s, u, w, slice, k, size, ao, col, shade, normal, vs)
	var mesh := ArrayMesh.new()
	if verts.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _all_lit(ao: PackedInt32Array) -> bool:
	return ao[0] == 3 and ao[1] == 3 and ao[2] == 3 and ao[3] == 3


static func _mergeable(mask: Dictionary, done: Dictionary, k: Vector2i, col: Color) -> bool:
	if done.has(k) or not mask.has(k):
		return false
	var e: Array = mask[k]
	return e[0] == col and _all_lit(e[1])


static func _emit_quad(verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray,
		indices: PackedInt32Array, d: int, s: int, u: int, w: int, slice: int, k: Vector2i,
		size: Vector2i, ao: PackedInt32Array, col: Color, shade: float, normal: Vector3, vs: float) -> void:
	var base := verts.size()
	var lin := col.srgb_to_linear()
	var corners := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]
	for ci in 4:
		var q := Vector3.ZERO
		q[d] = slice + (1 if s > 0 else 0)
		q[u] = k.x + corners[ci].x * size.x
		q[w] = k.y + corners[ci].y * size.y
		verts.append(q * vs)
		normals.append(normal)
		var f: float = AO_LEVELS[ao[ci]] * shade
		colors.append(Color(lin.r * f, lin.g * f, lin.b * f, 1.0))
	# Godot: clockwise = front; corners above are CCW for s > 0, so flip
	var flip_diag := ao[0] + ao[2] < ao[1] + ao[3]
	var tris: Array
	if flip_diag:
		tris = [1, 2, 3, 1, 3, 0]
	else:
		tris = [0, 1, 2, 0, 2, 3]
	if s > 0:
		for t in range(0, 6, 3):
			indices.append(base + tris[t])
			indices.append(base + tris[t + 2])
			indices.append(base + tris[t + 1])
	else:
		for t in tris:
			indices.append(base + t)
