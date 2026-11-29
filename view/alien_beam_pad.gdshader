shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.49, 0.67, 1.0, 1.0);
uniform float strength;
uniform float flow;

void fragment() {
	vec2 point = 2.0 * UV - 1.0;
	float radius = length(point);
	float angle = atan(point.y, point.x);
	float fill = 0.28 * (1.0 - smoothstep(0.1, 0.98, radius));
	float ring = 1.0 - smoothstep(0.012, 0.054, abs(radius - 0.82));
	float marks = step(0.40, fract(angle * 8.0 / TAU - flow * 0.16));
	float dashed = (1.0 - smoothstep(0.015, 0.060, abs(radius - 0.96))) * marks;
	float front = mix(0.13, 0.73, fract(flow));
	float ripple = 1.0 - smoothstep(0.023, 0.11, abs(radius - front));
	ALBEDO = mix(tint.rgb, vec3(0.82, 1.0, 1.0), max(ring, dashed) * 0.61);
	ALPHA = (fill + 0.31 * ring + 0.42 * dashed + 0.11 * ripple) * strength;
}
