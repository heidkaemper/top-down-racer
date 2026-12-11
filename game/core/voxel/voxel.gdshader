shader_type spatial;
// Vertex colours are linear and already contain baked voxel AO.
// A per-voxel hash adds a little colour variation, so merged quads still
// look like individual voxels.

uniform float voxel_size = 0.33;
uniform float jitter = 0.07;
uniform bool world_space = true;

varying vec3 cell_pos;
varying vec3 cell_n;

void vertex() {
	if (world_space) {
		cell_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		cell_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	} else {
		cell_pos = VERTEX;
		cell_n = NORMAL;
	}
}

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec3 cell = floor(cell_pos / voxel_size - cell_n * 0.5);
	float h = hash13(cell + 0.37);
	ALBEDO = COLOR.rgb * (1.0 + (h - 0.5) * 2.0 * jitter);
	ROUGHNESS = 0.88;
}
