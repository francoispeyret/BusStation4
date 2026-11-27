shader_type sky;

uniform vec4 horizon : source_color = vec4(1.0, 0.72, 0.49, 1.0);
uniform vec4 zenith : source_color = vec4(0.53, 0.64, 0.82, 1.0);
uniform vec3 sun_direction = vec3(0.1, 0.22, -0.97);
uniform vec3 moon_direction = vec3(-0.1, 0.25, -0.96);
uniform float night = 0.0;
uniform float storm = 0.0;
uniform float flash = 0.0;
uniform float bolt = 0.0;
uniform float bolt_azimuth = 0.0;
uniform float weather_time = 0.0;

float hash_cell(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float cloud_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash_cell(cell), hash_cell(cell + vec2(1.0, 0.0)), f.x),
			mix(hash_cell(cell + vec2(0.0, 1.0)), hash_cell(cell + 1.0), f.x), f.y);
}

float stars(vec2 uv) {
	vec2 grid = uv * vec2(250.0, 125.0);
	vec2 cell = floor(grid);
	float brightness = hash_cell(cell);
	vec2 center = vec2(hash_cell(cell + 17.0), hash_cell(cell - 9.0)) * 0.7 + 0.15;
	float radius = length(fract(grid) - center);
	return smoothstep(0.78, 1.0, brightness) * (1.0 - smoothstep(0.025, 0.080, radius));
}

// Les sommets restent fixes pendant toute la décharge.
float bolt_offset(float height, float strike) {
	float step_y = height * 90.0;
	float segment = floor(step_y);
	float kink = mix(hash_cell(vec2(segment, strike)), hash_cell(vec2(segment + 1.0, strike)), fract(step_y));
	return 0.16 * height + 0.028 * (kink - 0.5);
}

void sky() {
	float height = EYEDIR.y;
	float gradient = 0.55 * smoothstep(-0.04, 0.19, height) + 0.45 * smoothstep(0.02, 0.72, height);
	vec3 paint = mix(horizon.rgb, zenith.rgb, gradient);

	float solar_radius = distance(EYEDIR, sun_direction);
	float moon_radius = distance(EYEDIR, moon_direction);
	float dusk = (1.0 - night) * (1.0 - smoothstep(0.08, 0.47, sun_direction.y));
	float afterglow = (1.0 - smoothstep(0.0, 0.47, abs(height))) * (1.0 - smoothstep(0.12, 1.5, solar_radius));
	paint = mix(paint, vec3(1.0, 0.65, 0.39), dusk * afterglow * 0.29);
	if (night > 0.0) {
		float starlight = smoothstep(0.24, 0.9, night) * smoothstep(-0.01, 0.13, height);
		paint += vec3(0.53, 0.65, 0.82) * stars(SKY_COORDS) * starlight;
	}
	paint = mix(paint, vec3(1.0, 0.76, 0.48), (1.0 - night) * 0.46 * (1.0 - smoothstep(0.026, 0.23, solar_radius)));
	paint = mix(paint, vec3(1.0, 0.95, 0.77), (1.0 - night) * (1.0 - smoothstep(0.024, 0.028, solar_radius)));
	paint = mix(paint, vec3(0.57, 0.69, 0.91), night * 0.22 * (1.0 - smoothstep(0.026, 0.16, moon_radius)));
	vec2 lunar_offset = EYEDIR.xy - moon_direction.xy;
	float crater = 1.0 - smoothstep(0.004, 0.008, distance(lunar_offset, vec2(-0.008, 0.007)));
	crater += 1.0 - smoothstep(0.003, 0.006, distance(lunar_offset, vec2(0.005, -0.011)));
	paint = mix(paint, vec3(0.89, 0.92, 1.0) - vec3(0.11, 0.10, 0.07) * crater, night * (1.0 - smoothstep(0.024, 0.027, moon_radius)));

	if (storm > 0.0) {
		// Projection d’une couche de nuages sur la voûte, avec un horizon dégagé par la brume.
		vec2 cloud_uv = EYEDIR.xz / (0.12 + max(0.0, height)) + vec2(weather_time * 0.034, weather_time * 0.012);
		float clouds = 0.69 * cloud_noise(cloud_uv) + 0.31 * cloud_noise(cloud_uv * 2.6 + 4.3);
		float cloud_body = smoothstep(0.22, 0.82, clouds) * smoothstep(-0.008, 0.035, height);
		float altitude = smoothstep(-0.07, 0.31, height);
		vec3 rain_haze = mix(vec3(0.55, 0.61, 0.68), vec3(0.18, 0.23, 0.34), night);
		vec3 cloud_base = mix(vec3(0.20, 0.25, 0.34), vec3(0.056, 0.074, 0.13), night);
		vec3 overcast = mix(rain_haze, cloud_base, 0.15 + 0.36 * altitude + 0.46 * cloud_body);
		float cover = smoothstep(0.04, 0.92, storm + (cloud_body - 0.5) * 0.32);
		paint = mix(paint, overcast, storm * mix(0.44, 1.0, cover));

		if (flash > 0.0 || bolt > 0.0) {
			vec2 forward = vec2(sin(bolt_azimuth), -cos(bolt_azimuth));
			float along = dot(EYEDIR.xz, forward);
			float side = dot(EYEDIR.xz, vec2(-forward.y, forward.x));
			float glow = (1.0 - smoothstep(0.0, 0.54, length(vec2(side, (height - 0.11) * 1.6)))) * smoothstep(0.6, 0.95, along);
			paint += storm * flash * glow * (0.17 + 0.16 * cloud_body) * vec3(0.64, 0.73, 0.95);
			if (bolt > 0.0 && along > 0.8 && height < 0.26) {
				float strike = bolt_azimuth * 130.0 + 53.0;
				float trunk = abs(side - bolt_offset(height, strike));
				float fork = abs(side - bolt_offset(height, strike) - (0.078 - height) * 0.74);
				float branch = (1.0 - smoothstep(0.0005, 0.0022, fork)) * smoothstep(0.005, 0.055, height) * (1.0 - step(0.078, height));
				float line = 1.0 - smoothstep(0.0007, 0.0031, trunk);
				float halo = (1.0 - smoothstep(0.001, 0.013, trunk)) * 0.25;
				float ends = smoothstep(-0.015, 0.004, height) * (1.0 - smoothstep(0.17, 0.26, height));
				paint = mix(paint, vec3(0.9, 0.94, 1.0), storm * bolt * ends * min(1.0, line + halo + branch * 0.65));
			}
		}
	}
	COLOR = paint;
}
