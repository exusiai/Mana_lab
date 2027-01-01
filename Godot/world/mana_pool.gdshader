shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://world/paint_palette.gdshaderinc"

void fragment() {
	vec2 flow = UV * vec2(5.0, 9.0) + vec2(-TIME * 0.13, TIME * 0.04);
	float basin = pigment_noise(flow * vec2(0.75, 0.53));
	float ripple = pigment_noise((flow + vec2(basin * 0.36, basin * 0.6)) * vec2(1.0, 5.8));
	float glint = smoothstep(0.67, 0.94, ripple);
	vec2 rim = min(UV, 1.0 - UV);
	float shallows = 1.0 - smoothstep(0.01, 0.13, min(rim.x, rim.y));
	vec3 water = mix(vec3(0.09, 0.19, 0.24), vec3(0.23, 0.43, 0.47), basin * 0.72 + shallows * 0.28);
	ALBEDO = mix(water, vec3(0.63, 0.73, 0.71), glint * 0.27);
}
