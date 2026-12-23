shader_type spatial;
render_mode unshaded, shadows_disabled, world_vertex_coords;

uniform float flow = 0.0;
uniform float arch = 2.0;

void vertex() {
	float t = 1.0 - UV.y;
	VERTEX.y += arch * t * (1.0 - t);
}

void fragment() {
	float t = 1.0 - UV.y;
	float facing = abs(dot(normalize(NORMAL), VIEW));
	float wave = sin(t * 41.0 - flow * 17.0 + 1.6 * sin(18.84956 * UV.x));
	float foam = smoothstep(0.65, 0.97, wave + 0.52 * sin(43.9823 * UV.x + t * 9.0 - flow * 3.2));
	vec3 stream = mix(vec3(0.02, 0.25, 0.79), vec3(0.025, 0.78, 1.0), facing);
	stream = mix(stream, vec3(0.71, 0.95, 1.0), 0.8 * foam + 0.22 * (1.0 - facing));
	ALBEDO = OUTPUT_IS_SRGB ? pow(stream, vec3(1.0 / 2.2)) : stream;
}
