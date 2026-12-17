shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;

uniform vec2 load_offset;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Ombre de proximité sous la charge suspendue et les trains de roues.
float contact(vec2 center, vec2 extent) {
	vec2 offset = (world_pos.xz - center) / extent;
	return 1.0 - smoothstep(0.13, 1.0, dot(offset, offset));
}

void fragment() {
	vec2 cell = floor(world_pos.xz * 8.0);
	float grain = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	float near_bay = smoothstep(-6.0, 0.5, world_pos.z);
	vec3 ambient = mix(vec3(0.021, 0.023, 0.093), vec3(0.024, 0.016, 0.055), near_bay);
	float occlusion = max(contact(vec2(-0.2, -1.65) + load_offset, vec2(1.34, 0.94)),
		max(contact(vec2(-3.99, 0.92), vec2(1.40, 0.92)), contact(vec2(2.65, 2.26), vec2(0.93, 0.30))));
	ambient *= 1.0 - 0.63 * occlusion;
	EMISSION = OUTPUT_IS_SRGB ? pow(ambient, vec3(0.4545)) : ambient;
	// Les plages de lumière se concentrent sous les trois suspensions.
	vec2 p = vec2(min(abs(world_pos.x), abs(abs(world_pos.x) - 3.49)), world_pos.z - 1.14);
	float pool = exp(-0.57 * dot(p, p));
	vec3 tint = mix(vec3(0.18, 0.145, 0.26), vec3(0.53, 0.34, 0.21), pool);
	ALBEDO = (OUTPUT_IS_SRGB ? pow(tint, vec3(0.4545)) : tint) * (0.97 + 0.06 * grain - 0.66 * occlusion);
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		float intensity = OUTPUT_IS_SRGB ? 0.44 : 0.84;
		DIFFUSE_LIGHT += ALBEDO * ATTENUATION * LIGHT_COLOR * max(0.0, dot(NORMAL, LIGHT)) * intensity;
	}
}
