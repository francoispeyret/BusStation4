shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never, fog_disabled;

void fragment() {
	vec2 p = (UV - vec2(.5,.2)) * vec2(3.55,5.38);
	float drop = max(0., p.y);
	float glow = exp(-length(p * vec2(2.2,3.8)) * 1.4);
	float width = .43 + .42 * drop;
	float cone = (1.0 - smoothstep(width * .53, width, abs(p.x)))
		* smoothstep(-.02,.08,p.y) * exp(-1.07 * drop);
	vec2 edge = smoothstep(vec2(0.), vec2(.09), min(UV, 1. - UV));
	ALBEDO = vec3(1.,.42,.13);
	ALPHA = (.52 * glow + .29 * cone) * edge.x * edge.y;
}
