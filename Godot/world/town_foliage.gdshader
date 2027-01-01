shader_type spatial;
render_mode diffuse_lambert, specular_disabled, world_vertex_coords;

#include "res://world/paint_palette.gdshaderinc"

uniform bool meadow = false;
uniform vec4 pigment_dark : source_color = vec4(0.20, 0.31, 0.23, 1.0);
uniform vec4 pigment_light : source_color = vec4(0.65, 0.65, 0.37, 1.0);

varying vec3 leaf_at;
varying vec2 root_at;
varying float rise;

void vertex() {
	root_at = MODEL_MATRIX[3].xz;
	leaf_at = VERTEX;
	rise = VERTEX.y - MODEL_MATRIX[3].y;
	float tip = meadow ? clamp((VERTEX.y + 0.09) * 2.0, 0.0, 1.0) : smoothstep(1.0, 6.0, rise);
	float gust = sin(dot(root_at, vec2(0.58, 0.33)) - TIME * 1.65);
	float flutter = sin(TIME * 3.0 + VERTEX.y * 0.9 + root_at.y * 0.65);
	float movement = meadow ? 0.09 : 0.14;
	VERTEX.xz += vec2(0.9, 0.43) * movement * (0.72 * gust + 0.28 * flutter) * tip * tip;
}

void fragment() {
	float layers = pigment_noise(leaf_at.xz * 1.75 + leaf_at.y * vec2(1.3, -0.8));
	vec2 brush_uv = vec2(leaf_at.x + leaf_at.z * 0.74, leaf_at.y + leaf_at.z * 0.46);
	float marks = pigment_noise(brush_uv * vec2(10.5, 13.5) + layers * 0.7);
	float tone = smoothstep(0.34, 0.69, marks * 0.65 + layers * 0.35);
	if (meadow) {
		vec3 base = meadow_pigment(root_at, pigment_noise(root_at * 0.84));
		vec3 blade = mix(base, pigment_light.rgb, tone * 0.62);
		ALBEDO = mix(base, blade, smoothstep(0.03, 0.42, leaf_at.y + 0.09));
		EMISSION = ALBEDO * 0.1;
	} else {
		ALBEDO = mix(pigment_dark.rgb, pigment_light.rgb, tone * 0.78 + smoothstep(1.8, 6.0, rise) * 0.22);
	}
	ROUGHNESS = 1.0;
}
