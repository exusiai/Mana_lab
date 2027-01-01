shader_type spatial;
render_mode diffuse_lambert, specular_disabled, world_vertex_coords;

#include "res://world/paint_palette.gdshaderinc"

uniform vec4 pigment_dark : source_color = vec4(0.16, 0.22, 0.24, 1.0);
uniform vec4 pigment_light : source_color = vec4(0.38, 0.43, 0.39, 1.0);
uniform vec4 growth : source_color = vec4(0.24, 0.34, 0.30, 1.0);
uniform int pattern = 0;

varying vec3 stone_at;
varying vec3 face_normal;

void vertex() {
	stone_at = VERTEX;
	face_normal = NORMAL;
}

void fragment() {
	vec3 axis = abs(normalize(face_normal));
	vec2 plane = axis.y > 0.6 ? stone_at.xz :
		(axis.x > axis.z ? stone_at.zy : stone_at.xy);
	float broad = pigment_noise(plane * 0.43);
	float stroke = pigment_noise(vec2(plane.x + plane.y * 0.72, plane.y) * vec2(3.4, 7.0));
	float tone = smoothstep(0.19, 0.84, broad * 0.68 + stroke * 0.32);
	vec3 color = mix(pigment_dark.rgb, pigment_light.rgb, tone);
	if (pattern != 0) {
		vec2 scale = pattern == 1 ? vec2(1.48, 1.02) : vec2(1.04, 0.57);
		vec2 tile = (plane + (broad - 0.5) * vec2(0.16, 0.099)) / scale;
		tile.x += mod(floor(tile.y), 2.0) * 0.5;
		vec2 edge = abs(fract(tile) - 0.5);
		float joint = smoothstep(0.442, 0.508, max(edge.x, edge.y) + max(0.0, edge.x + edge.y - 0.81) * 0.36);
		color *= 0.84 + pigment_hash(floor(tile)) * 0.25;
		color *= 1.0 - joint * (0.20 + broad * 0.15);
	}
	float moss = smoothstep(0.48, 0.79, broad * 0.7 + stroke * 0.3);
	ALBEDO = mix(color, growth.rgb, moss * (0.34 + axis.y * 0.26));
	ROUGHNESS = 1.0;
}
