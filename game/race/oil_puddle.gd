class_name OilPuddle
extends RefCounted
## voxel oil puddle; spread() runs it apart

const SPREAD_TIME := 0.35
const CELL := 0.15
const THICK := 0.045

static var _material: ShaderMaterial

const SHADER := """
shader_type spatial;
render_mode cull_disabled;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 rainbow(float h) {
	return clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = world_pos.xz;
	float swirl = sin(p.x * 3.1 + sin(p.y * 4.3) * 1.6) + sin(p.y * 3.7 - p.x * 1.9 + TIME * 0.5);
	float film = smoothstep(1.0, 1.7, swirl);  // thin streaks, not a whole rainbow
	vec3 sheen = rainbow(fract(p.x * 0.5 + p.y * 0.37 + swirl * 0.25 + TIME * 0.03));
	ALBEDO = vec3(0.025, 0.02, 0.035) + sheen * film * 0.07;
	EMISSION = sheen * film * 0.03;
	ROUGHNESS = 0.07;
	METALLIC = 0.25;
	SPECULAR = 0.9;
}
"""


static func material() -> ShaderMaterial:
	if _material == null:
		var sh := Shader.new()
		sh.code = SHADER
		_material = ShaderMaterial.new()
		_material.shader = sh
	return _material


## CELL-sized x/z cells on the voxel raster
static func cells(rng: RandomNumberGenerator) -> Array[Vector2i]:
	var blobs: Array[Vector3] = []  # x, z, radius
	blobs.append(Vector3(0, 0, rng.randf_range(0.9, 1.05)))
	var n := rng.randi_range(3, 5)
	var a0 := rng.randf() * TAU
	for i in n:
		var a := a0 + i * TAU / n + rng.randf_range(-0.4, 0.4)
		var d := rng.randf_range(0.45, 0.85)
		blobs.append(Vector3(cos(a) * d, sin(a) * d, rng.randf_range(0.45, 0.8)))
	for i in rng.randi_range(4, 6):
		var a := rng.randf() * TAU
		var d := rng.randf_range(1.45, 1.85)
		blobs.append(Vector3(cos(a) * d, sin(a) * d, rng.randf_range(0.12, 0.2)))
	var out: Array[Vector2i] = []
	var r := int(ceil(2.2 / CELL))
	for x in range(-r, r):
		for z in range(-r, r):
			var c := (Vector2(x, z) + Vector2(0.5, 0.5)) * CELL
			for b in blobs:
				if c.distance_to(Vector2(b.x, b.y)) < maxf(b.z, CELL * 0.6):
					out.append(Vector2i(x, z))
					break
	return out


static func build(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	var g := VoxelGrid.new(CELL)
	for c in cells(rng):
		g.set_voxel(Vector3i(c.x, 0, c.y), Color("#08060c"))
	var mi := MeshInstance3D.new()
	mi.mesh = VoxelMesher.build(g, AABB(), true)
	mi.material_override = material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale.y = THICK / CELL  # one cell layer
	mi.position.y = 0.03
	root.add_child(mi)
	return root


## node must be in the tree
static func spread(node: Node3D) -> void:
	var full := node.scale
	node.scale = Vector3(full.x * 0.25, full.y, full.z * 0.25)
	var tw := node.create_tween()
	tw.tween_property(node, "scale", full, SPREAD_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
