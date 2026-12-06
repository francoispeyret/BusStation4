shader_type sky;

#include "res://view/cloud_light.gdshaderinc"
#include "res://view/sky_panorama.gdshaderinc"

uniform vec4 cloud_shadow : source_color = vec4(0.14, 0.39, 0.53, 1.0);
uniform vec4 cloud_light : source_color = vec4(0.69, 0.86, 0.81, 1.0);
uniform float cloud_cover = 0.62;
uniform vec3 sun_direction = vec3(0.1, 0.22, -0.97);
uniform vec3 moon_direction = vec3(-0.1, 0.25, -0.96);
uniform float storm = 0.0;
uniform float snowstorm = 0.0;
uniform float alien_shadow = 0.0;
uniform float flash = 0.0;
uniform float bolt = 0.0;
uniform float bolt_azimuth = 0.0;
uniform float cloud_time = 0.0;
uniform bool show_clouds = true;
uniform float twilight = 0.0;
uniform vec4 twilight_color : source_color = vec4(1.0, 0.67, 0.45, 1.0);
uniform float setting_sun : hint_range(0.0, 1.0) = 0.0;
// Intensité, normale horizontale et décalage du plan qui sépare le ciel en deux.
uniform vec4 junction_sky = vec4(0.0);
global uniform vec4 landscape_haze;
global uniform vec2 landscape_haze_distances;

const float CLOUD_HORIZON = -0.048;
const float HAZE_LAYER_HEIGHT = 18.0;

float hash_cell(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

void composite(inout vec4 paint, vec4 front) {
	paint = front + paint * (1.0 - front.a);
}

void cloud_lobe(inout vec4 bank, vec2 point, vec2 center, vec2 radii, vec2 lightward, vec3 shade, vec3 lit, float pigment) {
	vec2 ellipse = (point - center) / radii;
	float distance_squared = dot(ellipse, ellipse);
	float mask = 1.0 - smoothstep(0.94, 1.02, distance_squared);
	float dome = sqrt(max(0.0, 1.0 - distance_squared));
	float facing = dot(ellipse, lightward);
	float body = facing * 0.61 + dome * 0.63 + pigment * 0.15;
	float glaze = 0.14 * smoothstep(-0.43, -0.21, body)
		+ 0.32 * smoothstep(0.12, 0.43, body)
		+ 0.33 * smoothstep(0.54, 0.79, body);
	float rim = smoothstep(0.52, 0.92, distance_squared) * smoothstep(0.24, 0.88, facing);
	vec3 color = mix(shade, lit, clamp(glaze + 0.42 * rim, 0.0, 1.0));
	composite(bank, vec4(color, 1.0) * mask);
}

vec4 cloud_bank(vec2 point, vec2 lightward, vec3 shade, vec3 lit, float pigment) {
	if (abs(point.x) > 1.72 || abs(point.y) > 1.26) {
		return vec4(0.0);
	}
	// Les lobes se recouvrent comme des aplats de gouache. Le lavis déforme leurs bords.
	float wash = texture(cloud_noise, point * vec2(0.076, 0.079) + vec2(0.68, 0.57)).r - 0.5;
	point += vec2(wash * 0.12, wash * -0.09 + pigment * 0.016);
	vec4 bank = vec4(0.0);
	cloud_lobe(bank, point, vec2(-1.04, -0.24), vec2(0.58, 0.41), lightward, shade, lit, wash);
	cloud_lobe(bank, point, vec2(-0.60, 0.17), vec2(0.51, 0.69), lightward, shade, lit, wash);
	cloud_lobe(bank, point, vec2(-0.06, 0.32), vec2(0.45, 0.81), lightward, shade, lit, wash);
	cloud_lobe(bank, point, vec2(0.39, 0.12), vec2(0.51, 0.70), lightward, shade, lit, wash);
	cloud_lobe(bank, point, vec2(0.89, -0.17), vec2(0.54, 0.49), lightward, shade, lit, wash);
	cloud_lobe(bank, point, vec2(0.48, -0.28), vec2(0.57, 0.45), lightward, shade, lit, wash);
	cloud_lobe(bank, point, vec2(0.01, -0.04), vec2(0.52, 0.64), lightward, shade, lit, wash);
	cloud_lobe(bank, point, vec2(-0.55, -0.28), vec2(0.49, 0.48), lightward, shade, lit, wash);
	return bank;
}

vec4 cloud_layer(vec3 direction, float dusk, float pigment) {
	float drift = cloud_time * 0.0048;
	float azimuth = atan(direction.x, -direction.z) - drift;
	float cover = clamp(max(cloud_cover, max(storm, alien_shadow)), 0.0, 1.0);
	vec3 lit = mix(cloud_light.rgb, vec3(1.0, 0.61, 0.38), 0.46 * dusk);
	vec3 shade = mix(cloud_shadow.rgb, vec3(0.42, 0.30, 0.53), 0.25 * dusk);
	lit = mix(lit, vec3(0.37, 0.43, 0.61), night);
	shade = mix(shade, vec3(0.10, 0.14, 0.25), night);
	vec3 rim_light = mix(vec3(1.0, 0.86, 0.62), vec3(0.64, 0.76, 0.98), night);
	vec3 deep_shade = mix(vec3(0.09, 0.23, 0.37), vec3(0.06, 0.10, 0.23), night);
	lit = mix(lit, rim_light, 0.36 * cloud_light_source.w);
	shade = mix(shade, deep_shade, 0.29 * cloud_light_source.w);
	lit = mix(lit, mix(vec3(0.48, 0.48, 0.63), vec3(0.19, 0.24, 0.37), night), storm);
	shade = mix(shade, mix(vec3(0.20, 0.24, 0.38), vec3(0.065, 0.09, 0.18), night), storm);
	vec3 lantern = mix(sun_direction, moon_direction, night);
	vec2 lightward = normalize(vec2(lantern.x - 0.12, 0.45 + max(0.0, lantern.y)));

	// Le lavis lointain est projeté sur un plan et s'étire vers l'horizon.
	float depth = 0.15 + 0.66 * (direction.y - CLOUD_HORIZON);
	vec2 wash_uv = direction.xz * (0.11 / depth) + vec2(0.38, 0.59) - vec2(drift * 0.24, drift * 0.15);
	float field = texture(cloud_noise, wash_uv).r;
	float density = smoothstep(0.62 - 0.33 * cover, 0.79 - 0.25 * cover, field);
	vec4 bank = vec4(mix(shade, lit, 0.37), 1.0) * density * (0.30 + 0.52 * storm);

	float width = mix(0.25, 0.41, cover);
	float elevation = direction.y - mix(0.174, 0.115, cover);
	vec4 distant = cloud_bank(vec2(around(azimuth - 0.69) / (width * 1.21), (elevation - 0.018) / 0.123),
		lightward, shade, lit, pigment);
	composite(bank, distant * (0.46 + 0.49 * cover));
	float near_azimuth = -around(azimuth + 0.54);
	vec4 near = cloud_bank(vec2(near_azimuth / width, (elevation + 0.064 * near_azimuth) / 0.139),
		vec2(-lightward.x, lightward.y), shade, lit, pigment);
	composite(bank, near * (0.72 + 0.28 * cover));
	vec4 rear = cloud_bank(vec2(around(azimuth + 2.77) / (width * 1.44), (elevation - 0.007) / 0.15),
		lightward, shade, lit, pigment);
	composite(bank, rear * (0.59 + 0.39 * cover));
	return bank * smoothstep(CLOUD_HORIZON, 0.036, direction.y);
}

float stars(vec2 uv) {
	vec2 grid = uv * vec2(250.0, 125.0);
	vec2 cell = floor(grid);
	float brightness = hash_cell(cell);
	vec2 center = vec2(hash_cell(cell + 17.0), hash_cell(cell - 9.0)) * 0.7 + 0.15;
	float radius = length(fract(grid) - center);
	return smoothstep(0.78, 1.0, brightness) * (1.0 - smoothstep(0.025, 0.080, radius));
}

vec3 junction_sky_color(vec3 direction, float height, vec2 camera_xz, vec2 coords) {
	vec2 right = junction_sky.yz;
	vec2 forward = vec2(right.y, -right.x);
	float side = dot(direction.xz, right);
	float camera_side = dot(camera_xz, right) - junction_sky.w;
	float azimuth = atan(side, dot(direction.xz, forward));
	float drift = 0.027 * sin(cloud_time * 0.058);
	float pigment = texture(cloud_noise, coords * vec2(23.0, 43.0)).r - 0.5;
	float grain = texture(cloud_noise, coords * vec2(213.0, 391.0)).r - 0.5;
	float front = 0.041 * sin(height * 11.0 - 0.48) + pigment * 0.052;
	float boundary = side + clamp(camera_side / 165.0, -0.25, 0.25) + front;
	float storm_edge = smoothstep(-0.09, 0.10, boundary);
	float elevation = 0.81 * smoothstep(-0.015, 0.30, height) + 0.19 * smoothstep(0.02, 0.76, height);
	float cloud_fade = smoothstep(CLOUD_HORIZON, 0.042, height);
	vec2 lightward = vec2(-0.63, 0.78);

	vec3 pearl = mix(vec3(0.70, 0.91, 0.86), vec3(0.24, 0.44, 0.63), night);
	vec3 turquoise = mix(vec3(0.15, 0.58, 0.81), vec3(0.060, 0.19, 0.33), night);
	vec3 fair_sky = mix(pearl, turquoise, elevation);
	fair_sky += vec3(0.40, 0.58, 0.83) * stars(coords) * night * smoothstep(0.07, 0.24, height);
	vec3 milk_shade = mix(vec3(0.53, 0.70, 0.75), vec3(0.30, 0.45, 0.63), night);
	vec3 milk_light = mix(vec3(1.0, 0.96, 0.85), vec3(0.81, 0.87, 0.97), night);
	vec4 puffs = cloud_bank(vec2(around(azimuth + 0.26 - drift) / 0.060, (height - 0.104) / 0.029),
		lightward, milk_shade, milk_light, pigment) * 0.89;
	composite(puffs, cloud_bank(vec2(around(azimuth + 0.46 - drift) / 0.102, (height - 0.190) / 0.055),
		lightward, milk_shade, milk_light, pigment));
	composite(puffs, cloud_bank(vec2(around(azimuth + 0.74 - drift) / 0.085, (height - 0.127) / 0.040),
		lightward, milk_shade, milk_light, pigment));
	fair_sky = fair_sky * (1.0 - puffs.a * cloud_fade) + puffs.rgb * cloud_fade;

	vec3 purple_haze = mix(vec3(0.29, 0.25, 0.35), vec3(0.095, 0.10, 0.17), night);
	vec3 slate = mix(vec3(0.070, 0.082, 0.15), vec3(0.025, 0.031, 0.066), night);
	vec3 storm_sky = mix(purple_haze, slate, elevation);
	vec3 storm_shade = mix(vec3(0.044, 0.042, 0.082), vec3(0.019, 0.022, 0.052), night);
	vec3 storm_light = mix(vec3(0.27, 0.24, 0.36), vec3(0.13, 0.15, 0.24), night);
	vec4 clouds = cloud_bank(vec2(around(azimuth - 0.26 + drift) / 0.18, (height - 0.088) / 0.085),
		lightward, storm_shade, storm_light * 1.18, pigment) * 0.74;
	composite(clouds, cloud_bank(vec2(around(azimuth - 0.52 + drift) / 0.27, (height - 0.20) / 0.19),
		lightward, storm_shade, storm_light, pigment));
	composite(clouds, cloud_bank(vec2(around(azimuth - 0.83 + drift) / 0.34, (height - 0.36) / 0.24),
		lightward, storm_shade, storm_light * 0.83, pigment));
	storm_sky = storm_sky * (1.0 - clouds.a * cloud_fade) + clouds.rgb * cloud_fade;
	return mix(fair_sky, storm_sky, storm_edge) * (1.0 + 0.14 * pigment + 0.20 * grain);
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
	vec2 elevations = sky_elevations(EYEDIR);
	vec4 weights = AT_CUBEMAP_PASS ? vec4(0.0) : panorama_weights;
	float procedural = clamp(1.0 - dot(weights, vec4(1.0)), 0.0, 1.0);
	float weather_art = weights.z + weights.w;
	vec3 paint = sky_gradient(height);

	float brush = 0.0;
	float tooth = 0.0;
	if (!AT_CUBEMAP_PASS && procedural > 0.0) {
		brush = texture(cloud_noise, SKY_COORDS * vec2(18.0, 47.0)).r - 0.5;
		tooth = texture(cloud_noise, SKY_COORDS * vec2(231.0, 465.0)).r - 0.5;
	}

	float solar_radius = distance(EYEDIR, sun_direction);
	float sunlight = (1.0 - night) * (1.0 - alien_shadow);
	float moon_radius = distance(EYEDIR, moon_direction);
	float dusk = (1.0 - night) * (1.0 - alien_shadow) * (1.0 - smoothstep(0.08, 0.47, sun_direction.y));
	float afterglow = (1.0 - smoothstep(0.0, 0.47, abs(height))) * (1.0 - smoothstep(0.12, 1.5, solar_radius));
	paint = mix(paint, vec3(1.0, 0.65, 0.39), dusk * afterglow * 0.29);
	paint *= procedural;
	if (!AT_CUBEMAP_PASS && procedural < 1.0) {
		paint += sample_sky_panorama(EYEDIR, elevations, weights, 0.0);
	}
	if (!AT_CUBEMAP_PASS && twilight > 0.0) {
		// La brume prend la couleur du soleil entre les nuages peints et le paysage.
		float horizon_glow = exp(-8.0 * abs(height - max(0.0, sun_direction.y)));
		float sunward = smoothstep(0.40, 0.99, dot(EYEDIR, sun_direction));
		float scatter_glow = twilight * horizon_glow * sunward;
		paint = mix(paint, twilight_color.rgb, 0.36 * scatter_glow);
		paint += twilight_color.rgb * (0.10 * scatter_glow);
	}
	float opening = 0.0;
	float cloud_rim = 0.0;
	float transmission = 1.0;
	float lightward = 1.0 - smoothstep(0.15, 1.14, mix(solar_radius, moon_radius, night));
	if (show_clouds && !AT_CUBEMAP_PASS && procedural > 0.0 && cloud_light_source.w > 0.0 && height > 0.045) {
		// Les trouées dans le ciel et leurs taches lumineuses au sol partagent le même plan.
		float travel = max(CLOUD_LIGHT_HEIGHT - POSITION.y, 0.0) / height;
		float density = cloud_coverage(POSITION.xz + EYEDIR.xz * travel);
		// Fondre la projection rasante dans le lavis de l'horizon.
		float sky_weight = smoothstep(0.045, 0.17, height) * cloud_light_source.w * procedural;
		float projected_shadow = density * sky_weight;
		opening = (1.0 - density) * sky_weight;
		cloud_rim = 4.0 * density * (1.0 - density) * sky_weight;
		vec3 cloud_color = mix(cloud_shadow.rgb, vec3(0.10, 0.15, 0.28), night);
		paint = mix(paint, cloud_color, 0.46 * projected_shadow);
		transmission = 1.0 - 0.90 * projected_shadow;
	}
	if (night > 0.0) {
		float starlight = smoothstep(0.24, 0.9, night) * smoothstep(-0.01, 0.13, height)
			* transmission * (1.0 - weather_art);
		paint += vec3(0.53, 0.65, 0.82) * stars(SKY_COORDS) * starlight;
	}
	float sky_light = transmission * (1.0 - 0.92 * weather_art);
	float sun_disk_light = max(sunlight, setting_sun) * sky_light;
	sunlight *= sky_light;
	float moonlight = night * sky_light;
	paint = mix(paint, vec3(1.0, 0.76, 0.48), sunlight * 0.46 * (1.0 - smoothstep(0.026, 0.23, solar_radius)));
	float sun_disk = 1.0 - smoothstep(0.024, 0.028, solar_radius);
	paint = mix(paint, vec3(1.0, 0.95, 0.77), sun_disk_light * sun_disk);
	paint = mix(paint, vec3(0.57, 0.69, 0.91), moonlight * 0.22 * (1.0 - smoothstep(0.026, 0.16, moon_radius)));
	vec2 lunar_offset = EYEDIR.xy - moon_direction.xy;
	float crater = 1.0 - smoothstep(0.004, 0.008, distance(lunar_offset, vec2(-0.008, 0.007)));
	crater += 1.0 - smoothstep(0.003, 0.006, distance(lunar_offset, vec2(0.005, -0.011)));
	paint = mix(paint, vec3(0.89, 0.92, 1.0) - vec3(0.11, 0.10, 0.07) * crater, moonlight * (1.0 - smoothstep(0.024, 0.027, moon_radius)));

	if (storm > 0.0) {
		float altitude = smoothstep(-0.07, 0.31, height);
		vec3 rain_haze = mix(vec3(0.55, 0.61, 0.68), vec3(0.18, 0.23, 0.34), night);
		paint = mix(paint, rain_haze, storm * (0.73 - 0.24 * altitude) * (1.0 - weights.z));
	}
	// L'éclairage et les reflets de la scène ne lisent pas la cubemap du ciel.
	float cloud_body = 0.0;
	if (show_clouds && !AT_CUBEMAP_PASS && procedural > 0.0 && height > CLOUD_HORIZON) {
		vec4 clouds = cloud_layer(EYEDIR, dusk, brush);
		clouds *= (1.0 - 0.66 * opening * lightward) * procedural;
		cloud_body = clouds.a;
		paint = paint * (1.0 - cloud_body) + clouds.rgb * mix(1.0, 0.49, alien_shadow);
	}
	float scatter = lightward * (0.25 * opening * (1.0 - cloud_body) + 0.17 * cloud_rim);
	paint = mix(paint, mix(vec3(1.0, 0.83, 0.55), vec3(0.64, 0.76, 0.98), night), scatter);
	paint *= 1.0 + (0.11 * brush + 0.29 * tooth) * procedural;
	if (snowstorm > 0.0) {
		vec3 low_cloud = mix(vec3(0.65, 0.73, 0.80), vec3(0.45, 0.53, 0.64), night);
		vec3 high_cloud = mix(vec3(0.42, 0.52, 0.63), vec3(0.25, 0.34, 0.47), night);
		float altitude = smoothstep(-0.02, 0.62, height);
		paint = mix(paint, mix(low_cloud, high_cloud, altitude), snowstorm * (0.97 - 0.16 * altitude) * (1.0 - weights.w));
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
	if (!AT_CUBEMAP_PASS && junction_sky.x > 0.0) {
		paint = mix(paint, junction_sky_color(EYEDIR, elevations.x, POSITION.xz, SKY_COORDS), junction_sky.x);
	}
	COLOR = paint;
	if (!AT_CUBEMAP_PASS) {
		// Un rayon rasant traverse une plus grande épaisseur de brume.
		float distance_in_layer = HAZE_LAYER_HEIGHT / max(abs(sin(elevations.x)), 0.001);
		float beyond = max(0.0, distance_in_layer - landscape_haze_distances.x);
		// La brume s'accumule au-delà des reliefs visibles.
		float density = 1.0 - pow(1.0 - landscape_haze.a, 3.0);
		float haze = density * (1.0 - exp(-beyond / landscape_haze_distances.y));
		FOG = vec4(landscape_haze.rgb, haze);
	}
}
