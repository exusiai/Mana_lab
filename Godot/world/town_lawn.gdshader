shader_type spatial;
render_mode diffuse_lambert;

#include "res://world/paint_palette.gdshaderinc"

varying vec2 ground_at;

void vertex() {
	ground_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 brush_uv = vec2(ground_at.x + 0.55 * ground_at.y, ground_at.y - 0.55 * ground_at.x);
	ALBEDO = meadow_pigment(ground_at, pigment_noise(brush_uv * vec2(2.1, 0.78)));
	ROUGHNESS = 1.0;
}
