float pigment_hash(vec2 at) {
	return fract(sin(dot(at, vec2(127.1, 311.7))) * 43758.5453);
}

float pigment_noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(at));
	return mix(mix(pigment_hash(cell), pigment_hash(cell + vec2(1.0, 0.0)), f.x),
		mix(pigment_hash(cell + vec2(0.0, 1.0)), pigment_hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

vec3 meadow_pigment(vec2 at, float brush) {
	float patches = pigment_noise(at * 0.19);
	float strokes = smoothstep(0.18, 0.78, brush);
	vec3 moss = mix(vec3(0.235, 0.305, 0.215), vec3(0.365, 0.405, 0.255), patches);
	return mix(moss, vec3(0.46, 0.455, 0.295), strokes * (0.15 + patches * 0.44));
}
