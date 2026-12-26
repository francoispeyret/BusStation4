shader_type spatial;
varying vec2 tile;

void vertex() {
	tile = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float noise_at(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * 0.1031);
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

void fragment() {
	vec2 cell = (tile + vec2(0.8)) / 1.6;
	vec2 line = abs(fract(cell) - vec2(.5));
	float gap = 1.0 - smoothstep(.49, .505, max(line.x, line.y));
	float dye = noise_at(floor(cell));
	float grain = noise_at(floor(tile * 94.0));
	float streak = noise_at(floor(tile * vec2(5., 35.)));
	vec3 hue = mix(vec3(.131,.103,.17), vec3(.185,.156,.23), dye);
	ALBEDO = hue * (.87 + .16 * grain + .09 * streak) * (.8 + .2 * gap);
	ROUGHNESS = .55 + .22 * grain;
}
