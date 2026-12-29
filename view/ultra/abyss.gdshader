shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never;

uniform sampler2D waves : repeat_enable, filter_linear_mipmap;
uniform float clock;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, CLIP_SPACE_FAR, 1.0);
}

void fragment() {
	vec2 p = SCREEN_UV;
	float reach = smoothstep(0.1, 2.65, clock);
	float x = (p.x - 0.72) / (0.53 + p.y);
	float shafts = texture(waves, vec2(x, clock * 0.064)).r;
	float beams = texture(waves, vec2(3.0 * x, clock * 0.14)).r;
	float light = pow(1.0 - p.y, 1.9) * (0.37 + 0.44 * shafts + 0.19 * beams);
	float gleam = exp(-8.0 * length(vec2(p.x - 0.72, p.y * 1.25)));
	ALBEDO = vec3(0.001, 0.004, 0.021) + (0.1 + reach) * (
		vec3(0.004, 0.4, 0.65) * light + vec3(0.27, 0.9, 1.0) * gleam);
}
