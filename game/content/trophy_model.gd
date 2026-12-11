class_name TrophyModel
extends RefCounted
## Golden voxel trophy.

const VOXEL := 0.1
const GOLD := Color("#ffc83d")
const GOLD_DARK := Color("#e0a020")
const WOOD := Color("#6b3e22")


static func build() -> MeshInstance3D:
	var g := VoxelGrid.new(VOXEL)
	g.fill_shape(Vector3(-1.3, 0, -1.3), Vector3(1.3, 2.6, 1.3), func(p: Vector3) -> Variant:
		var r := Vector2(p.x, p.z).length()
		var y := p.y
		if y < 0.35:  # wooden base
			return WOOD if absf(p.x) < 0.75 and absf(p.z) < 0.75 else null
		if y < 0.5:
			return GOLD_DARK if r < 0.55 else null
		if y < 1.1:  # stem
			return GOLD if r < 0.16 + (0.25 if y < 0.6 else 0.0) else null
		if y < 2.4:  # bowl: wider at top, hollow
			var outer := 0.3 + (y - 1.1) * 0.5
			var inner := outer - 0.14 if y > 1.3 else 0.0
			if r < outer and r >= inner:
				return GOLD_DARK if y > 2.25 else GOLD
			# handles on both sides
			var hx := absf(p.x) - (outer + 0.25)
			if absf(p.z) < 0.09 and y > 1.4 and y < 2.2 and Vector2(hx, y - 1.8).length() < 0.32 and Vector2(hx, y - 1.8).length() > 0.18:
				return GOLD
		return null)
	var mi := MeshInstance3D.new()
	mi.mesh = VoxelMesher.build(g, AABB(), false)
	mi.material_override = VoxelMaterial.get_shared(VOXEL, false)
	return mi
