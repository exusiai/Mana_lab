shader_type canvas_item;
render_mode unshaded;

uniform vec2 plate_size = vec2(752.0, 424.0);
uniform float dusk : hint_range(0.0, 1.0) = 0.0;
uniform vec2 focus = vec2(0.5, 0.56);
uniform sampler2D scene_plate : filter_nearest, repeat_disable;

vec3 read_plate(vec2 uv, vec2 pixel) {
	return texture(scene_plate, (floor(uv / pixel) + 0.5) * pixel).rgb;
}

void fragment() {
	vec2 pixel = 1.0 / plate_size;
	float plane = abs(UV.y - focus.y);
	float halo = smoothstep(0.21, 0.53, plane);
	vec3 rgb = read_plate(UV, pixel);
	if (halo > 0.001) {
		vec2 step_uv = pixel * mix(1.0, 5.0, halo);
		vec3 haze = read_plate(UV + vec2(step_uv.x, 0.0), pixel)
			+ read_plate(UV - vec2(step_uv.x, 0.0), pixel)
			+ read_plate(UV + vec2(0.0, step_uv.y), pixel)
			+ read_plate(UV - vec2(0.0, step_uv.y), pixel);
		rgb = mix(rgb, haze * 0.25, halo * 0.7);
	}
	vec2 p = UV - vec2(0.5, 0.49);
	float vignette = smoothstep(0.15, 0.66, dot(p * vec2(1.0, 1.15), p * vec2(1.0, 1.15)));
	// Lift the low tones, easing the gain into a gentle highlight shoulder.
	float luma = dot(rgb, vec3(0.2126, 0.7152, 0.0722));
	rgb *= 1.0 + mix(0.22, 0.38, dusk) * (1.0 - smoothstep(0.08, 0.65, luma));
	rgb = mix(rgb * vec3(1.025, 1.01, 0.975), rgb * vec3(0.96, 1.015, 1.035), dusk);
	rgb = min(rgb, vec3(0.76)) + max(rgb - vec3(0.76), vec3(0.0)) * 0.86;
	rgb = mix(rgb, vec3(0.085, 0.118, 0.154), dusk * (1.0 - smoothstep(-0.2, 0.26, UV.y)) * 0.55);
	rgb *= 1.0 - vignette * mix(0.15, 0.30, dusk);
	vec3 graded = floor(clamp(rgb, 0.0, 1.0) * 54.0 + 0.5) / 54.0;
	rgb = mix(rgb, graded, 0.55);
	COLOR = vec4(rgb, 1.0);
}
