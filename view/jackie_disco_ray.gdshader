shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float strength = 1.0;
uniform float reveal = 0.0;
uniform vec4 reward_color : source_color = vec4(1.0);

void fragment() {
	float across = abs(UV.x * 2.0 - 1.0);
	float core = 1.0 - smoothstep(0.08, 0.54, across);
	float fringe = 1.0 - smoothstep(0.38, 1.0, across);
	float falloff = 1.0 - smoothstep(0.18, 1.0, UV.y);
	vec3 tint = mix(COLOR.rgb, reward_color.rgb, reveal);
	ALBEDO = mix(tint, vec3(1.0, 0.96, 1.0), core * 0.58);
	ALPHA = strength * falloff * (core * 0.71 + fringe * 0.30);
}
