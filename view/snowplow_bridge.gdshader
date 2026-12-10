shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float opacity = 0.0;

void fragment() {
	float edge = smoothstep(0.0, 0.028, min(UV.x, 1.0 - UV.x));
	float end_fade = smoothstep(0.0, 0.065, UV.y) * (1.0 - smoothstep(0.83, 1.0, UV.y));
	ALBEDO = COLOR.rgb;
	ALPHA = 0.658 * opacity * edge * end_fade;
}
