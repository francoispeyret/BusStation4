shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform float clock;
varying vec3 glow;

void vertex() {
	float age = max(0.0, clock - INSTANCE_CUSTOM.x);
	vec3 seed = INSTANCE_CUSTOM.yzw;
	vec3 velocity = vec3((seed.x - 0.5) * 32.0, -9.0 - 34.0 * seed.y, 4.0 + seed.z * 20.0);
	vec3 center = MODEL_MATRIX[3].xyz + velocity * age;
	center.y -= 9.0 * age * age;
	float blink = pow(0.5 + 0.5 * cos(19.0 * age + 17.0 * seed.z), 3.0);
	float active = smoothstep(0.0, 0.095, age) * (1.0 - smoothstep(1.25, 2.0, age));
	float scale = (0.49 + seed.x * 1.0 + blink * 1.15) * active;
	glow = mix(vec3(0.32, 0.96, 1.0), vec3(1.0, 0.64, 0.27), seed.z) * (0.7 + blink);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(center + mat3(INV_VIEW_MATRIX) * VERTEX * scale, 1.0);
}

void fragment() {
	vec2 p = abs(UV - 0.5) * 2.0;
	float star = max(0.0, 1.0 - length(p) - 16.0 * p.x * p.y);
	ALBEDO = glow;
	ALPHA = star + 0.25 * exp(-6.0 * length(p));
}
