shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_add;

uniform float phase;
uniform float surge;
varying float axial;

void vertex() {
	axial = VERTEX.y + 0.5;
}

void fragment() {
	float edge = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float train = smoothstep(0.55, 1.0, sin(axial * 37.7 - phase));
	ALBEDO = mix(vec3(1.0, 0.028, 0.005), vec3(1.0, 0.29, 0.035), surge + 0.3 * train);
	ALPHA = (0.14 + 0.46 * edge * edge) * (0.74 + 0.26 * train);
}
