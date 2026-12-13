class_name TrackBuilder
extends RefCounted
## Bakes a TrackDef into a TrackRuntime scene (written by tools/build_tracks.gd).

const CHECKPOINT_SPACING := 25.0


static func build(def: TrackDef, include_visuals := true) -> TrackRuntime:
	var curve := TrackCurve.from_def(def)
	var rt := TrackRuntime.new()
	rt.name = "Track"
	rt.def = def
	rt.start_s = curve.wrap_s(def.start_fraction * curve.length)
	rt.start_slots = start_slots(curve, rt.start_s)
	var cps := PackedFloat32Array()
	for i in int(curve.length / CHECKPOINT_SPACING):
		cps.append(curve.wrap_s(rt.start_s + i * CHECKPOINT_SPACING))
	rt.checkpoint_s = cps

	var path := Path3D.new()
	path.name = "Centerline"
	path.curve = curve.to_curve3d()
	_add(rt, path)
	_add(rt, BarrierBuilder.build(def, curve))
	if include_visuals:
		var road := Node3D.new()
		road.name = "Road"
		_add(rt, road)
		for mi in RoadMeshBuilder.build(def, curve, rt.start_s):
			_add(road, mi, rt)
		var grid := TerrainBuilder.build_grid(def, curve)
		PropsBuilder.add_props(grid, def, curve, rt.start_s)
		BarrierBuilder.add_visuals(grid, def, curve)
		var terrain := Node3D.new()
		terrain.name = "Terrain"
		_add(rt, terrain)
		for mi in TerrainBuilder.build_chunks(grid):
			_add(terrain, mi, rt)
		var lava_grid := TerrainBuilder.build_lava_grid(def, curve)
		if lava_grid.count() > 0:
			var lava := Node3D.new()
			lava.name = "Lava"
			_add(rt, lava)
			var lava_mat := TerrainBuilder.lava_material()
			for mi in TerrainBuilder.build_chunks(lava_grid, lava_mat):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_add(lava, mi, rt)
		_add(rt, TerrainBuilder.ground_plane(def))
		if def.world == "volcano":
			_add(rt, PropsBuilder.volcano_smoke(def))
	return rt


## two per row, rows 4.5 apart, first row 5 behind the line
const START_SLOTS := 12


static func start_slots(curve: TrackCurve, start_s: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for k in START_SLOTS:
		var row := k / 2
		var lateral := -1.6 if k % 2 == 0 else 1.6
		var s := curve.wrap_s(start_s - 5.0 - row * 4.5)
		var t := curve.tangent_at(s)
		var right := t.cross(Vector3.UP)
		out.append(Transform3D(Basis(right, Vector3.UP, -t), curve.offset_point(s, lateral)))
	return out


static func _add(parent: Node, child: Node, owner_node: Node = null) -> void:
	parent.add_child(child)
	child.owner = owner_node if owner_node != null else parent
	for c in child.get_children():
		_set_owner_recursive(c, child.owner)


static func _set_owner_recursive(n: Node, o: Node) -> void:
	n.owner = o
	for c in n.get_children():
		_set_owner_recursive(c, o)
