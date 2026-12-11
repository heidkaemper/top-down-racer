shader_type canvas_item;
// Miniature look: sharp band in the middle, blur towards top and bottom.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float focus_band = 0.18;
uniform float max_lod = 2.5;

void fragment() {
	float lod = smoothstep(focus_band, 0.5, abs(SCREEN_UV.y - 0.5)) * max_lod;
	COLOR = textureLod(screen_tex, SCREEN_UV, lod);
}
