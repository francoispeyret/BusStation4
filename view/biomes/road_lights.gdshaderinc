uniform vec4 reflected_lamps[5];
uniform int reflection_count = 0;
uniform vec4 tail_position;
uniform vec3 tail_right;
uniform float headlamp_offset;

// Projeter la source dans le plan de la chaussée. Étirer le reflet vers l'œil,
// puis le déchirer avec les mêmes rides que celles du reflet du ciel.
float wet_streak(vec3 point, vec3 eye, vec3 source, float ripple, float width) {
	vec2 line = source.xz - point.xz;
	vec2 axis = -eye.xz / max(0.01, length(eye.xz));
	float along = dot(line, axis);
	float across = dot(line, vec2(axis.y, -axis.x)) + ripple * width;
	float lengthwise = along * eye.y - source.y * length(eye.xz);
	float attenuation = smoothstep(-0.2, 0.45, along) * (1.0 - smoothstep(0.0, 0.9 + source.y, abs(lengthwise)));
	return attenuation * (1.0 - smoothstep(0.0, width + 0.055 * along, abs(across)));
}

vec3 wet_lights(vec3 point, vec3 eye, float ripple) {
	vec3 light = vec3(0.0);
	for (int i = 0; i < reflection_count; i++) {
		vec4 source = reflected_lamps[i];
		if (source.w != 0.0) {
			vec3 tint = source.w > 0.0 ? vec3(0.67, 0.28, 0.062) : vec3(0.11, 0.35, 0.53);
			light += tint * abs(source.w) * wet_streak(point, eye, vec3(source.x, abs(source.y), source.z), ripple, 0.86);
		}
	}
	float red = wet_streak(point, eye, tail_position.xyz + tail_right, ripple, 0.19)
		+ wet_streak(point, eye, tail_position.xyz - tail_right, ripple, 0.19);
	return light + vec3(0.96, 0.085, 0.027) * red * tail_position.w;
}

float twin_beams(vec3 point) {
	vec3 delta = point - headlight_origin.xyz;
	float along = dot(delta.xz, headlight_axis.xz);
	float across = abs(dot(delta.xz, vec2(headlight_axis.z, -headlight_axis.x)));
	float offset = across - headlamp_offset;
	float core = exp(-offset * offset / (0.13 + along * along * 0.024));
	return headlight_origin.w * core * smoothstep(0.0, 1.65, along) * (1.0 - smoothstep(1.7, 9.0, along));
}


// Tracer aussi le trapèze sur la partie de bitume qui prolonge le trottoir.
vec3 shop_light(vec3 point, float distance_to_eye) {
	vec3 color = vec3(0.0);
	if (reflection_count > 0 && distance_to_eye < 70.0) {
		for (int i = 0; i < reflection_count; i++) {
			vec4 source = reflected_lamps[i];
			if (source.w > 0.0) {
				float reach = (source.x - point.x) * sign(source.y) + 2.6;
				float span = 2.6 + 0.24 * reach;
				float u = abs(point.z - source.z - 0.22 * reach) / max(span, 0.1);
				float pool = smoothstep(0.0, 1.1, reach) * (1.0 - smoothstep(3.0, 12.0, reach));
				float bars = 0.56 + 0.44 * smoothstep(0.012, 0.037, abs(u - 0.34));
				pool *= bars * (1.0 - smoothstep(0.88, 1.0, u));
				color += vec3(0.53, 0.25, 0.051) * pool * source.w;
			}
		}
	}
	return color;
}
