shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, blend_add;

uniform float clock;

void vertex() {
	float age = max(clock - UV.x, 0.0);
	float wave = sin(15.0 * UV.x + 2.0 * clock) + 0.3 * cos(29.0 * UV.x);
	float spread = smoothstep(0.0, 0.55, age);
	VERTEX.y += (UV.y - 0.19) * (4.0 + 27.0 * spread) + wave * 2.4 * spread;
	VERTEX.z += (UV.y - 0.19) * 7.0 * spread;
}

void fragment() {
	float age = clock - UV.x;
	float x = UV.x * 260.0 + clock * 4.0;
	float beams = 0.66 + 0.15 * sin(x) + 0.18 * cos(1.76 * x) + 0.12 * sin(x * 3.1);
	vec3 glow = mix(vec3(0.05, 0.97, 0.47), vec3(0.05, 0.47, 1.0), COLOR.r);
	float height = UV.y;
	float core = exp(-24.0 * abs(height - 0.19));
	ALBEDO = mix(glow, vec3(0.69, 0.12, 1.0), smoothstep(0.25, 0.92, height)) + 0.28 * core;
	float alive = smoothstep(0.0, 0.04, age) * (1.0 - smoothstep(1.13, 2.6, age));
	ALPHA = alive * beams * smoothstep(0.0, 0.19, height) * (0.65 + 0.85 * core) * (1.0 - smoothstep(0.15, 1.0, height));
}
