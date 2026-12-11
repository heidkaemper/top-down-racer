extends TestCase


func _triangles_with_normal(mesh: ArrayMesh, n: Vector3) -> int:
	var arrays := mesh.surface_get_arrays(0)
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var count := 0
	for t in range(0, idx.size(), 3):
		if normals[idx[t]].dot(n) > 0.99:
			count += 1
	return count


func test_single_voxel_has_five_faces() -> void:
	var g := VoxelGrid.new(1.0)
	g.set_voxel(Vector3i(0, 0, 0), Color.RED)
	var mesh := VoxelMesher.build(g)
	var idx: PackedInt32Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	assert_eq(idx.size(), 30, "5 faces = 10 triangles = 30 indices")


func test_greedy_merges_flat_top() -> void:
	var g := VoxelGrid.new(0.5)
	for x in 4:
		for z in 4:
			g.set_voxel(Vector3i(x, 0, z), Color.GREEN)
	var mesh := VoxelMesher.build(g)
	assert_eq(_triangles_with_normal(mesh, Vector3.UP), 2, "flat 4x4 top must be one quad")
