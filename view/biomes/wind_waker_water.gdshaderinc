// Motif et distorsion adaptés de Wind Waker 2d Water Shader (CC0), port Godot 4 par zeludtnecniv.
// https://godotshaders.com/shader/wind-waker-2d-water-shader-godot-4/
group_uniforms Water;
// Le masque périodique pré-calcule les 75 cercles du shader d'origine.
uniform sampler2D water_pattern : filter_linear_mipmap, repeat_enable;
uniform float water_tile_size : hint_range(4.0, 60.0, 0.5) = 24.0;
uniform float water_distortion_speed : hint_range(0.0, 4.0, 0.05) = 1.15;
uniform float shore_wave_speed : hint_range(0.0, 1.0, 0.01) = 0.34;
group_uniforms;

float shore_foam(vec2 point, float distance, float pixel_width, float time) {
	float swell = sin(dot(point, vec2(0.27, 0.39)) - 0.65 * time);
	float ripples = sin(dot(point, vec2(-0.53, 0.76)) + 0.44 * time);
	float rim_width = 0.042 + 0.018 * swell + 0.009 * ripples;
	float rim = 1.0 - smoothstep(rim_width, rim_width + max(0.009, pixel_width), distance);

	// La phase décroît vers la rive. La variation latérale découpe chaque crête.
	float phase = distance * 1.75 + time * shore_wave_speed + 0.12 * swell + 0.045 * ripples;
	float crest_distance = abs(fract(phase + 0.5) - 0.5);
	float crest_width = 0.062 + 0.030 * ripples;
	float crest = 1.0 - smoothstep(crest_width, crest_width + max(0.015, 1.75 * pixel_width), crest_distance);
	crest *= smoothstep(-0.86, 0.32, swell + 0.37 * ripples);
	crest *= smoothstep(0.06, 0.21, distance) * (1.0 - smoothstep(0.50, 1.0, distance));
	crest *= 1.0 - smoothstep(0.035, 0.17, pixel_width);
	return max(0.91 * rim, 0.83 * crest);
}

vec3 wind_waker_water(vec3 base, vec2 point, vec2 shore, float time) {
	vec2 uv = point / water_tile_size;
	float motion = time * water_distortion_speed;
	float d1 = uv.x + uv.y + 0.07 * motion;
	float d2 = 1.3 * (uv.x + uv.y + 0.25) + 0.5 * motion;
	vec2 distortion = 0.15 * vec2(sin(d1), cos(d1)) + 0.05 * vec2(sin(d2), cos(d2));
	float shade = texture(water_pattern, uv + distortion).r;
	float foam = texture(water_pattern, vec2(1.0) - uv - distortion.yx).r;
	vec3 foam_color = vec3(0.875, 0.988, 1.0);
	vec3 water = mix(base, base * vec3(0.73, 0.85, 0.92), shade);
	water = mix(water, foam_color, 0.67 * foam);

	float pixel_width = fwidth(shore.x) / max(shore.y, 0.001);
	if (shore.y > 0.0 && shore.x < shore.y) {
		water = mix(water, foam_color, shore_foam(point, shore.x / shore.y, pixel_width, time));
	}
	return water;
}
