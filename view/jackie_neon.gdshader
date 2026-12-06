shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

uniform float phase = 0.0;
uniform float gain = 1.0;

void fragment() {
	float around = UV.x - phase;
	vec3 rgb = 0.5 + 0.5 * cos(TAU * (around + vec3(0.0, 0.67, 0.33)));
	vec3 dye = mix(rgb, rgb * rgb, 0.58);
	float trail = 0.48 + 0.52 * pow(0.5 + 0.5 * cos(TAU * (around * 2.0 + phase)), 4.0);
	float tube = 1.0 - smoothstep(0.024, 0.100, abs(UV.y - 0.34));
	float halo = 1.0 - smoothstep(0.0, 0.65, abs(UV.y - 0.34));
	ALBEDO = mix(dye, vec3(1.0, 0.94, 1.0), 0.31 * tube);
	ALPHA = clamp(gain * trail * (0.91 * tube + 0.30 * halo), 0.0, 1.0);
}
