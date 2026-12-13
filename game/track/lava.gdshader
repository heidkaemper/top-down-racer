shader_type spatial;
// Glowing lava, slow pulse; vertex colour = base tint.

uniform float glow = 0.6;
uniform float pulse = 0.25;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float w = sin(TIME * 1.3 + world_pos.x * 0.35 + world_pos.z * 0.22)
		* sin(TIME * 0.7 - world_pos.z * 0.41 + world_pos.x * 0.13);
	ALBEDO = COLOR.rgb * 0.6;
	EMISSION = COLOR.rgb * (glow + pulse * w);
	ROUGHNESS = 0.6;
}
