class_name VoxelGrid
extends RefCounted
## Sparse voxel grid: Vector3i -> Color (sRGB).

var voxel_size: float
var cells: Dictionary = {}  # Vector3i -> Color


func _init(size: float) -> void:
	voxel_size = size


func set_voxel(p: Vector3i, c: Color) -> void:
	cells[p] = c


func has_voxel(p: Vector3i) -> bool:
	return cells.has(p)


func get_color(p: Vector3i) -> Color:
	return cells.get(p, Color(0, 0, 0, 0))


func count() -> int:
	return cells.size()


func cell_of(world: Vector3) -> Vector3i:
	return Vector3i((world / voxel_size).floor())


func center_of(p: Vector3i) -> Vector3:
	return (Vector3(p) + Vector3(0.5, 0.5, 0.5)) * voxel_size


## fn(world_center) -> Color or null, for cells centred in [from, to]
func fill_shape(from: Vector3, to: Vector3, fn: Callable) -> void:
	var a := cell_of(from)
	var b := cell_of(to)
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				var p := Vector3i(x, y, z)
				var c = fn.call(center_of(p))
				if c != null:
					cells[p] = c


## square XZ chunks, chunk_cells wide
func bucket_by_chunk(chunk_cells: int) -> Dictionary:
	var out := {}
	for p: Vector3i in cells:
		var k := Vector2i(floori(float(p.x) / chunk_cells), floori(float(p.z) / chunk_cells))
		if not out.has(k):
			out[k] = []
		out[k].append(p)
	return out
