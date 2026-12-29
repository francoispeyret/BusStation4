shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

void fragment() {
	float edge = abs(UV.x * 2.0 - 1.0);
	ALBEDO = mix(vec3(0.006, 0.001, 0.014), vec3(2.0, 0.012, 0.092), smoothstep(0.18, 0.55, edge));
	ALPHA = UV.y * (1.0 - smoothstep(0.54, 1.0, edge));
}
