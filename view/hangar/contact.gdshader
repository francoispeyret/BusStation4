shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled;
void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float falloff = length(max(p - vec2(.39,.55), vec2(0.0)) / vec2(.6,.44));
	ALBEDO = vec3(.009, .005, .021);
	ALPHA = (1.0 - smoothstep(.0, 1., falloff)) * .82;
}
