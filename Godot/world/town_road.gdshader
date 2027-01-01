shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

#include "res://world/paint_palette.gdshaderinc"

uniform sampler2D cobbles : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 ground_at;

void vertex() {
	ground_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float brush = pigment_noise(ground_at * vec2(2.35, 1.3));
	vec3 stone = texture(cobbles, UV).rgb;
	float value = dot(stone, vec3(0.299, 0.587, 0.114));
	stone = mix(vec3(0.28, 0.32, 0.33), vec3(0.69, 0.635, 0.53), smoothstep(0.22, 0.77, value));
	vec3 ground = meadow_pigment(ground_at, brush);
	float margin = smoothstep(0.76, 1.0, abs(UV2.x) + (brush - 0.5) * 0.21);
	ALBEDO = mix(stone, ground, margin * 0.94);
	ROUGHNESS = 1.0;
}
