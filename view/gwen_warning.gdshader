shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float strength = 0.85;

void fragment() {
	vec2 edge = min(UV, 1.0 - UV);
	float border = 1.0 - smoothstep(0.024, 0.033, min(edge.x, edge.y));
	float stripes = 1.0 - step(0.22, fract(UV.x * 2.5 + UV.y * 6.5));
	ALBEDO = mix(vec3(0.47, 0.15, 0.03), vec3(1.0, 0.67, 0.16), max(border, stripes));
	ALPHA = strength * max(border, 0.24 + 0.53 * stripes);
}
