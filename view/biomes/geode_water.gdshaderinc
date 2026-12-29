// Les faces de la nappe et l’asphalte partagent les mêmes repères lumineux.
uniform vec4 geode_lights[24];
uniform int geode_count = 0;
uniform vec4 geode_drops[8];
uniform int geode_drips = 0;

vec3 geode_reflections(vec3 point, vec3 eye, float ripple, float surface) {
	vec3 color = vec3(0.0);
	for (int i = 0; i < geode_count; i++) {
		vec4 source = geode_lights[i];
		float depth = abs(point.z - source.z);
		if (depth > 88.0) {
			continue;
		}
		vec3 tint = vec3(1.0, 0.49, 0.17);
		float width = 0.37;
		if (source.w > 2.5) {
			tint = vec3(1.0, 0.29, 0.60);
			width = 7.5;
		} else if (source.w > 0.5) {
			tint = source.w < 1.5 ? vec3(0.16, 0.84, 0.98) : vec3(0.78, 0.35, 1.0);
			width = 3.2;
		}
		vec3 lamp = source.xyz - vec3(0.0, surface, 0.0);
		float streak = wet_streak(point, eye, lamp, ripple, width);
		float fade = smoothstep(-145.0, -91.0, lamp.z) * (1.0 - smoothstep(39.0, 65.0, lamp.z));
		color += tint * streak * fade;
	}
	return color;
}

vec3 geode_mirror(vec3 point, vec3 eye, float time) {
	if (geode_interior <= 0.0) {
		return vec3(0.0);
	}
	vec2 p = point.xz - vec2(0.0, course_paint_scroll);
	float stroke = sin(dot(p, vec2(0.49, 3.3)) + 0.83 * time) * cos(dot(p, vec2(0.23, -8.7)) - time);
	float ripple = stroke * 0.26 + 0.12 * sin(p.y * 1.28 + time);
	vec3 gloss = geode_reflections(point, eye, ripple, -0.78) * water_reflection_strength * geode_water.x;
	vec3 light = vec3(0.071, 0.12, 0.26) + gloss * (0.39 + 0.18 * stroke);
	for (int i = 0; i < geode_drips; i++) {
		vec4 drop = geode_drops[i];
		float age = fract(0.145 * time + drop.w) - 0.72;
		if (age >= 0.0) {
			float d = distance(point.xz, drop.xz);
			float ring = 1.0 - smoothstep(0.012, 0.094, abs(d - 5.7 * age));
			light += vec3(0.51, 0.71, 0.88) * ring * (1.0 - smoothstep(0.01, 0.27, age));
		}
	}
	return reflected_energy(light) * geode_interior;
}
