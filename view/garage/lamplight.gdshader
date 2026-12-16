shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never;

void fragment() {
	vec2 pos = (UV - vec2(0.5, 0.20)) * vec2(2.4, 3.9);
	float y = max(pos.y, 0.0);
	float aura = exp(-length(pos * vec2(2.2, 3.4)) * 1.9);
	float width = 0.33 + 0.41 * y;
	float beam = (1.0 - smoothstep(width * 0.55, width, abs(pos.x)))
		* smoothstep(-0.02, 0.04, pos.y) * exp(-1.42 * y);
	ALBEDO = vec3(1.0, 0.355, 0.081);
	ALPHA = aura * 0.9 + beam * 0.19;
}
