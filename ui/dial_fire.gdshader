shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform float fire_time = 0.0;

void vertex() {
	float phase = UV2.x;
	if (UV2.y > 1.5) {
		float age = fract(fire_time * (0.61 + 0.10 * sin(phase)) + phase * 0.79);
		float sparkle = sin(3.14159 * age);
		VERTEX -= NORMAL;
		VERTEX += NORMAL * vec3(1.45, 3.0, 1.15) * sparkle;
		VERTEX.x += age * 4.5 * sin(phase + age * 4.2);
		VERTEX.y += age * (41.0 + 13.0 * cos(phase));
	} else {
		float t = UV.y;
		float wave = fire_time * (4.3 + 1.6 * sin(phase)) + phase;
		float curl = sin(wave - 6.5 * t) + 0.35 * sin(1.61 * wave - 10.3 * t);
		VERTEX.x += t * (3.8 + 5.6 * t) * curl;
		VERTEX.y += t * t * (6.3 * sin(wave * 0.83) + 2.6 * sin(wave * 1.63 - t));
		VERTEX.z += t * 2.6 * cos(wave - 4.5 * t);
	}
}

void fragment() {
	if (UV2.y > 1.5) {
		ALBEDO = mix(vec3(1.0, 0.43, 0.09), vec3(1.0, 0.90, 0.53), abs(NORMAL.z));
	} else {
		float t = UV.y;
		float facing = max(dot(normalize(NORMAL), normalize(vec3(-0.25, 0.18, 1.0))), 0.0);
		float flow = sin(t * 7.8 - fire_time * 3.2 + UV2.x);
		float spine = UV.x + 0.13 + t * (0.37 * flow + 0.12 * cos(UV2.x));
		float core = 1.0 - smoothstep(0.06, 0.75, abs(spine));
		float heat = 0.32 - 0.39 * t + 0.26 * facing + 0.18 * UV2.y;
		heat += 0.33 * core * (1.0 - 0.57 * t) + 0.04 * sin(UV2.x + 2.5 * t);
		vec3 red = vec3(0.88, 0.13, 0.065);
		vec3 orange = vec3(1.0, 0.36, 0.055);
		vec3 gold = vec3(1.0, 0.70, 0.12);
		vec3 ivory = vec3(1.0, 0.95, 0.65);
		vec3 fire = mix(red, orange, smoothstep(0.03, 0.42, heat));
		fire = mix(fire, gold, smoothstep(0.38, 0.72, heat));
		ALBEDO = mix(fire, ivory, smoothstep(0.70, 1.0, heat));
	}
}
