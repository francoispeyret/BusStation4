shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform float growth;
uniform float charge;
uniform float wave;

void vertex() {
	// Les plaques arrivent l’une après l’autre par le dessus du car.
	float closed = smoothstep(0.0, 0.21, growth - 0.79 * UV.y);
	VERTEX.y += (1.0 - closed) * 0.70;
}

void fragment() {
	float edge = smoothstep(0.89, 0.97, UV.x);
	float inset = 1.0 - smoothstep(0.01, 0.06, abs(UV.x - 0.65));
	float energy = 1.0 - smoothstep(0.0, 0.20, abs(wave - UV.y));
	float closed = smoothstep(0.0, 0.21, growth - 0.79 * UV.y);
	vec3 jade = mix(vec3(0.012, 0.24, 0.17), vec3(0.06, 0.91, 0.57), 1.0 - UV.x);
	vec3 gold = vec3(1.0, 0.71, 0.14);
	ALBEDO = mix(jade, gold, edge) + vec3(0.11, 0.60, 0.31) * (energy + 0.7 * inset);
	ALPHA = charge * closed * (0.25 + 0.49 * edge + 0.14 * inset + 0.14 * energy);
}
