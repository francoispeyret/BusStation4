shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
uniform float clock;
varying vec3 seed;
varying float opacity;

void vertex() {
	float id = float(INSTANCE_ID);
	seed = fract(vec3(0.38197, 0.72735, 0.21874) * id);
	float age = max(0.0, clock - 2.03 - 1.61 * seed.x);
	float gust = smoothstep(2.5, 4.0, clock);
	float a = seed.y * TAU + age * 3.9;
	float radius = 3.5 + 6.0 * age + 7.0 * seed.z;
	vec3 center = vec3(12.0 - 8.0 * gust, age * (2.1 + 12.0 * seed.z), 17.0 + 9.0 * gust);
	center.xz += vec2(cos(a), sin(a)) * radius;
	float size = (6.0 + 14.0 * age + 10.0 * gust) * (0.6 + seed.y * 0.5) * smoothstep(0.0, 0.05, age);
	opacity = smoothstep(0.0, 0.33, age) * (0.28 + 0.46 * gust);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(center + mat3(INV_VIEW_MATRIX) * VERTEX * size, 1.0);
}

void fragment() {
	vec2 p = UV - 0.5;
	vec2 wind = p * 0.37 + seed.xy - vec2(clock * 0.11, clock * 0.06);
	float noise = texture(noise_map, wind).r;
	float cloud = texture(noise_map, wind * 1.36 - noise * 0.08).r;
	float density = 1.0 - smoothstep(0.02, 0.50, length(p) + 0.19 * (noise - 0.5));
	vec3 clay = vec3(0.36, 0.068, 0.025);
	vec3 sun = vec3(1.4, 0.81, 0.21);
	ALBEDO = mix(clay, sun, clamp(cloud * 0.53 + 0.32 * seed.z - p.y, 0.0, 1.0));
	ALPHA = density * opacity * smoothstep(0.18, 0.68, cloud);
}
