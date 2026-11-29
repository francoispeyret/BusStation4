shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform float strength = 0.0;
uniform float shimmer = 0.0;

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float down = smoothstep(0.0, 0.1, 1.0 - UV.y);
	float up = smoothstep(0.0, 0.04, UV.y);
	float bands = 0.89 + 0.11 * sin(UV.x * 94.24778 + shimmer) * sin(UV.x * 43.9823 - shimmer);
	float core = pow(facing, 2.2);
	ALBEDO = mix(vec3(1.0, 0.61, 0.20), vec3(1.0, 0.96, 0.71), core);
	ALPHA = strength * core * down * up * bands;
}
