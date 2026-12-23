shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never;

void fragment() {
	vec2 size = vec2(2.4, 3.9);
	vec2 pos = (UV - vec2(0.5, 0.20)) * size;
	float y = max(pos.y, 0.0);
	float aura = exp(-length(pos * vec2(2.2, 3.4)) * 1.66);
	float width = 0.33 + 0.41 * y;
	float beam = (1.0 - smoothstep(width * 0.55, width, abs(pos.x)))
		* smoothstep(-0.02, 0.04, pos.y) * exp(-1.42 * y);
	// Éteindre progressivement la lueur avant les bords du plan, même incliné.
	vec2 edge = min(UV, 1.0 - UV) * size;
	vec2 fade = smoothstep(vec2(0.0), vec2(0.30), edge);
	ALBEDO = vec3(1.0, 0.355, 0.081);
	ALPHA = (aura * 0.9 + beam * 0.23) * fade.x * fade.y;
}
