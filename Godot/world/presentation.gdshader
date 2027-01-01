shader_type canvas_item;
render_mode unshaded;

uniform float dusk : hint_range(0.0, 1.0) = 0.0;
uniform float depth_tint : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D scene_plate : filter_linear, repeat_disable;

void fragment() {
	vec3 rgb = texture(scene_plate, UV).rgb;
	vec2 p = UV - vec2(0.5, 0.49);
	float vignette = smoothstep(0.15, 0.66, dot(p * vec2(1.0, 1.15), p * vec2(1.0, 1.15)));
	// Lift the low tones, easing the gain into a gentle highlight shoulder.
	float luma = dot(rgb, vec3(0.2126, 0.7152, 0.0722));
	rgb *= 1.0 + mix(0.22, 0.38, dusk) * (1.0 - smoothstep(0.08, 0.65, luma));
	rgb = mix(rgb * vec3(1.025, 1.01, 0.975), rgb * vec3(0.96, 1.015, 1.035), dusk);
	rgb = min(rgb, vec3(0.76)) + max(rgb - vec3(0.76), vec3(0.0)) * 0.86;
	rgb = mix(rgb, mix(vec3(0.085, 0.118, 0.154), vec3(0.11, 0.075, 0.17), depth_tint),
		dusk * (1.0 - smoothstep(-0.20, 0.22, UV.y)) * 0.24);
	rgb *= 1.0 - vignette * mix(0.10, 0.22, dusk);
	COLOR = vec4(rgb, 1.0);
}
