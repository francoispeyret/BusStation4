shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, depth_test_disabled;

uniform sampler2D dust : filter_linear_mipmap, repeat_enable;
uniform float strength;
uniform float age;
uniform vec2 center;

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
}

void fragment() {
	// Laisser la zone de conduite et les objets happés au centre lisibles.
	vec2 p = SCREEN_UV - center;
	float edge = smoothstep(0.045, 0.55, length(p));
	vec2 wind = p * vec2(0.52, 1.15) - vec2(age * 0.45, age * 0.083);
	wind.y += 0.36 * p.x * p.x;
	float swirl = texture(dust, wind).r;
	float gust = texture(dust, wind * vec2(1.8, 4.3) + vec2(age * 0.18, swirl * 0.19)).r;
	float grains = texture(dust, wind * vec2(5.5, 23.0)).r;
	float cloud = smoothstep(0.23, 0.79, 0.59 * swirl + 0.30 * gust + 0.11 * grains);
	ALBEDO = mix(vec3(0.53, 0.21, 0.045), vec3(1.0, 0.69, 0.22), cloud);
	ALPHA = strength * (0.09 + edge * (0.24 + 0.52 * cloud));
}
