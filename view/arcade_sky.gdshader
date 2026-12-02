shader_type sky;

uniform vec4 horizon : source_color = vec4(1.0, 0.72, 0.49, 1.0);
uniform vec4 zenith : source_color = vec4(0.53, 0.64, 0.82, 1.0);
uniform vec3 sun_direction = vec3(0.1, 0.22, -0.97);
uniform vec3 moon_direction = vec3(-0.1, 0.25, -0.96);
uniform float night = 0.0;
uniform float storm = 0.0;
uniform float snowstorm = 0.0;
uniform float alien_shadow = 0.0;
uniform float flash = 0.0;
uniform float bolt = 0.0;
uniform float bolt_azimuth = 0.0;
uniform float cloud_time = 0.0;
uniform bool show_clouds = true;
uniform sampler2D cloud_noise : hint_default_black, filter_linear_mipmap, repeat_enable;

const float CLOUD_HORIZON = -0.087;

float hash_cell(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

vec4 cloud_layer(vec3 direction, float dusk) {
	// La perspective étire la couche à l'horizon. Le bruit contient déjà les octaves.
	float depth = 0.19 + 0.56 * (direction.y - CLOUD_HORIZON);
	vec2 uv = direction.xz * (0.10 / depth) + vec2(0.37, 0.58);
	uv -= cloud_time * vec2(0.0042, 0.0013);
	float field = texture(cloud_noise, uv).r;
	float threshold = mix(0.53, 0.38, alien_shadow);
	threshold = mix(threshold, 0.31, storm);
	float density = smoothstep(threshold, threshold + 0.15, field);
	float opacity = density * smoothstep(CLOUD_HORIZON, 0.008, direction.y);

	// Un échantillon décalé vers la lumière donne du relief aux lobes.
	vec2 lightward = mix(sun_direction.xz, moon_direction.xz, night) * 0.46 - direction.xz;
	float neighbor = texture(cloud_noise, uv + 0.026 * lightward).r;
	float light = clamp(0.62 + 2.4 * (field - neighbor) - 0.28 * density, 0.0, 1.0);
	vec3 lit = mix(vec3(1.0, 0.98, 0.94), vec3(1.0, 0.82, 0.64), 0.70 * dusk);
	vec3 shade = mix(vec3(0.68, 0.75, 0.85), horizon.rgb, 0.26 * dusk);
	lit = mix(lit, vec3(0.32, 0.39, 0.52), night);
	shade = mix(shade, vec3(0.11, 0.15, 0.25), night);
	lit = mix(lit, mix(vec3(0.45, 0.50, 0.59), vec3(0.19, 0.24, 0.35), night), storm);
	shade = mix(shade, mix(vec3(0.22, 0.27, 0.36), vec3(0.065, 0.09, 0.16), night), storm);
	return vec4(mix(shade, lit, light), opacity);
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
	float sunlight = (1.0 - night) * (1.0 - alien_shadow);
	float moon_radius = distance(EYEDIR, moon_direction);
	float dusk = (1.0 - night) * (1.0 - alien_shadow) * (1.0 - smoothstep(0.08, 0.47, sun_direction.y));
	float afterglow = (1.0 - smoothstep(0.0, 0.47, abs(height))) * (1.0 - smoothstep(0.12, 1.5, solar_radius));
	paint = mix(paint, vec3(1.0, 0.65, 0.39), dusk * afterglow * 0.29);
	if (night > 0.0) {
		float starlight = smoothstep(0.24, 0.9, night) * smoothstep(-0.01, 0.13, height);
		paint += vec3(0.53, 0.65, 0.82) * stars(SKY_COORDS) * starlight;
	}
	paint = mix(paint, vec3(1.0, 0.76, 0.48), sunlight * 0.46 * (1.0 - smoothstep(0.026, 0.23, solar_radius)));
	paint = mix(paint, vec3(1.0, 0.95, 0.77), sunlight * (1.0 - smoothstep(0.024, 0.028, solar_radius)));
	paint = mix(paint, vec3(0.57, 0.69, 0.91), night * 0.22 * (1.0 - smoothstep(0.026, 0.16, moon_radius)));
	vec2 lunar_offset = EYEDIR.xy - moon_direction.xy;
	float crater = 1.0 - smoothstep(0.004, 0.008, distance(lunar_offset, vec2(-0.008, 0.007)));
	crater += 1.0 - smoothstep(0.003, 0.006, distance(lunar_offset, vec2(0.005, -0.011)));
	paint = mix(paint, vec3(0.89, 0.92, 1.0) - vec3(0.11, 0.10, 0.07) * crater, night * (1.0 - smoothstep(0.024, 0.027, moon_radius)));

	if (storm > 0.0) {
		float altitude = smoothstep(-0.07, 0.31, height);
		vec3 rain_haze = mix(vec3(0.55, 0.61, 0.68), vec3(0.18, 0.23, 0.34), night);
		paint = mix(paint, rain_haze, storm * (0.73 - 0.24 * altitude));
	}
	// L'éclairage et les reflets de la scène ne lisent pas la cubemap du ciel.
	float cloud_body = 0.0;
	if (show_clouds && !AT_CUBEMAP_PASS && height > CLOUD_HORIZON) {
		vec4 clouds = cloud_layer(EYEDIR, dusk);
		cloud_body = clouds.a;
		paint = mix(paint, clouds.rgb * mix(1.0, 0.44, alien_shadow), cloud_body);
	}
	if (snowstorm > 0.0) {
		vec3 low_cloud = mix(vec3(0.65, 0.73, 0.80), vec3(0.45, 0.53, 0.64), night);
		vec3 high_cloud = mix(vec3(0.42, 0.52, 0.63), vec3(0.25, 0.34, 0.47), night);
		float altitude = smoothstep(-0.02, 0.62, height);
		paint = mix(paint, mix(low_cloud, high_cloud, altitude), snowstorm * (0.97 - 0.16 * altitude));
	}

	if (storm > 0.0 && (flash > 0.0 || bolt > 0.0)) {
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
	COLOR = paint;
}
