shader_type sky;

#include "res://view/cloud_light.gdshaderinc"
#include "res://view/sky_panorama.gdshaderinc"

uniform vec4 cloud_shadow : source_color = vec4(0.14, 0.39, 0.53, 1.0);
uniform vec4 cloud_light : source_color = vec4(0.69, 0.86, 0.81, 1.0);
uniform float gallery_depth = 0.0;
uniform float cloud_cover = 0.62;
uniform vec3 sun_direction = vec3(0.1, 0.22, -0.97);
uniform vec3 moon_direction = vec3(-0.1, 0.25, -0.96);
uniform float storm = 0.0;
uniform float snowstorm = 0.0;
uniform float sandstorm = 0.0;
uniform float sand_time = 0.0;
uniform float sand_sun_height = 0.075;
uniform float flash = 0.0;
uniform float bolt = 0.0;
uniform float bolt_azimuth = 0.0;
uniform float cloud_time = 0.0;
uniform float aurora = 0.0;
uniform float aurora_time = 0.0;
uniform bool show_clouds = true;
uniform float twilight = 0.0;
uniform vec4 twilight_color : source_color = vec4(1.0, 0.67, 0.45, 1.0);
uniform float setting_sun : hint_range(0.0, 1.0) = 0.0;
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
	float cover = clamp(max(cloud_cover, storm), 0.0, 1.0);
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
	vec2 grid = uv * vec2(512.0, 256.0);
	vec2 cell = floor(grid);
	float brightness = hash_cell(cell);
	vec2 center = vec2(hash_cell(cell + 17.0), hash_cell(cell - 9.0)) * 0.64 + 0.18;
	vec2 offset = fract(grid) - center;
	// Mesurer la distance à l'écran pour garder les étoiles rondes sur les côtés.
	vec2 dx = dFdx(grid);
	vec2 dy = dFdy(grid);
	float area = max(abs(dx.x * dy.y - dx.y * dy.x), 0.000001);
	vec2 pixels = vec2(offset.x * dy.y - offset.y * dy.x, offset.y * dx.x - offset.x * dx.y) / area;
	// Étaler l'énergie des points sous-pixel pour éviter le scintillement en virage.
	float core = min(0.0012 / area, 0.38);
	float variance = core + 0.20;
	float intensity = smoothstep(0.75, 1.0, brightness);
	return intensity * intensity * (core / variance) * exp(-0.5 * dot(pixels, pixels) / variance);
}

vec3 moon_surface(vec2 point) {
	// Le grain déjà utilisé par les nuages dessine les mers et les petits cratères.
	float relief = textureLod(cloud_noise, vec2(0.63, 0.42) + point * 0.16, 0.0).r;
	float seas = smoothstep(0.42, 0.67, relief);
	float edge = smoothstep(0.62, 1.0, dot(point, point));
	vec3 pearl = mix(vec3(0.91, 0.95, 1.0), vec3(1.0, 0.93, 0.87), aurora);
	return pigment_rgb(pearl * (1.0 - 0.20 * seas - 0.14 * edge));
}

// Une nappe plissée, avec une lisière menthe étroite sous les rais turquoise.
// Les plis se déplacent plus lentement que les filaments à l'intérieur du voile.
vec3 aurora_curtain(float azimuth, float elevation, float phase, float spread) {
	float drift = aurora_time * 0.062;
	float x = azimuth + phase;
	float fold = 6.3 * x + 0.52 * sin(8.7 * x + drift) - 0.34 * sin(drift + phase);
	float edge = 0.052 * sin(fold) + 0.020 * cos(2.4 * fold + 0.74 * drift)
		+ 0.009 * sin(17.0 * x - drift);
	float height_scale = 1.0 + 0.21 * sin(5.2 * x - drift);
	float h = (elevation / spread - edge) * height_scale;
	float grain = x + 0.075 * h + 0.010 * sin(12.0 * x - drift);
	float band = textureLod(cloud_noise, vec2(0.61 * grain, phase + 0.031 * drift), 0.0).r;
	float rays = textureLod(cloud_noise, vec2(5.1 * grain - 0.046 * drift, 0.37 + 0.088 * h), 0.0).r;
	float threads = textureLod(cloud_noise, vec2(14.0 * grain + 0.061 * drift, phase + 0.17 * h), 0.0).r;
	float folds = smoothstep(0.18, 0.78, band + 0.13 * cos(fold - 0.3));
	float streaks = smoothstep(0.18, 0.81, mix(rays, threads, 0.36));
	float veil = smoothstep(-0.006, 0.012, h) * exp(-max(0.0, h) * (15.0 - 7.0 * streaks));
	float glow = exp(-abs(h) * 36.0);
	vec3 tint = mix(vec3(0.25, 1.0, 0.39), vec3(0.018, 0.51, 0.36), smoothstep(0.0, 0.079, h));
	tint = mix(tint, vec3(0.10, 0.18, 0.36), smoothstep(0.07, 0.23, h));
	return (0.31 + 0.69 * folds) * (tint * veil * (0.68 + 0.39 * streaks)
		+ vec3(0.036, 0.27, 0.13) * glow);
}

// Les sommets restent fixes pendant toute la décharge.
float bolt_offset(float height, float strike) {
	float step_y = height * 90.0;
	float segment = floor(step_y);
	float kink = mix(hash_cell(vec2(segment, strike)), hash_cell(vec2(segment + 1.0, strike)), fract(step_y));
	return 0.16 * height + 0.028 * (kink - 0.5);
}

// Un soleil de cuivre troue le front de poussière. Les deux couches de sable
// traversent le disque à des vitesses différentes, en coordonnées du ciel.
vec3 dust_sky(vec3 ray) {
	vec2 p = vec2(atan(ray.x, -ray.z), ray.y);
	vec2 wind = p * vec2(0.26, 0.57) - vec2(sand_time * 0.056, 0.0);
	float mass = texture(cloud_noise, wind).r;
	float veil = texture(cloud_noise, wind * vec2(1.7, 3.8) + vec2(-0.06 * sand_time, 0.18 * mass)).r;
	float layer = smoothstep(0.26, 0.73, 0.64 * mass + 0.36 * veil);
	float height = smoothstep(-0.02, 0.20, p.y + 0.14 * (layer - 0.54));
	vec3 shade = mix(vec3(0.81, 0.29, 0.075), vec3(0.14, 0.035, 0.16), height);
	shade += vec3(0.21, 0.11, 0.074) * (1.0 - layer);
	float r = length(p - vec2(0.21, sand_sun_height));
	float glow = exp(-8.5 * r) + 0.64 * exp(-46.0 * abs(r - 0.061));
	float disc = 1.0 - smoothstep(0.058, 0.062, r);
	float streak = texture(cloud_noise, wind * vec2(0.84, 6.4)).r;
	float light = (1.0 - 0.91 * smoothstep(0.43, 0.82, streak * 0.65 + 0.35 * mass));
	return pigment_rgb(shade) + light * (glow * vec3(1.5, 0.41, 0.045) + disc * vec3(2.6, 1.62, 0.43));
}

void sky() {
	float height = EYEDIR.y;
	vec2 elevations = sky_elevations(EYEDIR);
	vec4 weights = AT_CUBEMAP_PASS ? vec4(0.0) : panorama_weights;
	float procedural = AT_CUBEMAP_PASS ? 1.0 : procedural_sky_weight(weights);
	float weather_art = AT_CUBEMAP_PASS ? 0.0 : weights.z + weights.w + alien_shadow;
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
	paint = painted_horizon(paint, elevations.x) * procedural;
	if (!AT_CUBEMAP_PASS && procedural < 1.0) {
		paint += sample_sky_panorama(EYEDIR, elevations, weights, 0.0);
	}
	if (!AT_CUBEMAP_PASS && twilight > 0.0 && sea_light.z < 1.0) {
		// La brume prend la couleur du soleil entre les nuages peints et le paysage.
		float horizon_glow = exp(-8.0 * abs(height - max(0.0, sun_direction.y)));
		float sunward = smoothstep(0.40, 0.99, dot(EYEDIR, sun_direction));
		float scatter_glow = (1.0 - sea_light.z) * twilight * horizon_glow * sunward;
		paint = mix(paint, twilight_color.rgb, 0.36 * scatter_glow);
		paint += twilight_color.rgb * (0.10 * scatter_glow);
	}
	float opening = 0.0;
	float cloud_rim = 0.0;
	float transmission = 1.0;
	float lightward = 1.0 - smoothstep(0.15, 1.14, mix(solar_radius, moon_radius, night));
	// Réserver la projection au ciel procédural, les panoramas ont déjà leurs nuages peints.
	if (show_clouds && !AT_CUBEMAP_PASS && procedural > 0.0 && cloud_light_source.w > 0.0 && height > 0.045) {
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
	if (night > 0.24 && !AT_CUBEMAP_PASS) {
		float starlight = smoothstep(0.24, 0.9, night) * smoothstep(0.02, 0.15, elevations.x)
			* transmission * (1.0 - weather_art) * (1.0 - sea_light.z);
		starlight *= 1.0 - 0.78 * cloud_cover * (weights.x + weights.y);
		paint += reflected_energy(vec3(1.12, 1.22, 1.40) * stars(SKY_COORDS) * starlight);
	}
	if (!AT_CUBEMAP_PASS && aurora > 0.0 && height > -0.10 && height < 0.78) {
		float heading = atan(EYEDIR.x, -EYEDIR.z);
		float altitude = asin(height);
		// Depuis le poste de conduite on aperçoit déjà le voile lointain.
		// Le recul découvre les replis hauts au-dessus du Lapin.
		vec3 curtains = aurora_curtain(heading, altitude - 0.232, -0.51, 1.0);
		curtains += 0.35 * aurora_curtain(heading, altitude - 0.027, 1.72, 0.67);
		float extent = (1.0 - smoothstep(0.54, 1.17, abs(heading - 0.04)))
			* smoothstep(-0.10, 0.005, height) * (1.0 - smoothstep(0.58, 0.78, height));
		paint += reflected_energy(aurora * extent * curtains * 0.74);
	}
	float sky_light = (1.0 - sea_light.z) * transmission * (1.0 - 0.92 * weather_art);
	float sun_disk_light = max(sunlight, setting_sun) * sky_light;
	sunlight *= sky_light;
	float moonlight = night * sky_light;
	paint = mix(paint, pigment_rgb(vec3(1.0, 0.76, 0.48)), sunlight * 0.46 * (1.0 - smoothstep(0.026, 0.23, solar_radius)));
	float sun_disk = 1.0 - smoothstep(0.024, 0.028, solar_radius);
	paint = mix(paint, vec3(1.0, 0.95, 0.77), sun_disk_light * sun_disk);
	paint += reflected_energy(vec3(0.14, 0.18, 0.37) * aurora * exp(-16.0 * moon_radius));
	if (moonlight > 0.0) {
		float radius = mix(0.017, 0.036, aurora);
		float distance_to_rim = max(0.0, moon_radius - radius);
		float glow = 0.27 * exp(-66.0 * distance_to_rim) + 0.16 * exp(-10.0 * distance_to_rim);
		paint += reflected_energy(vec3(0.62, 0.77, 1.0) * glow * moonlight);
		float disk = 1.0 - smoothstep(radius - 0.0008, radius + 0.0008, moon_radius);
		if (disk > 0.0) {
			paint = mix(paint, moon_surface((EYEDIR.xy - moon_direction.xy) / radius), moonlight * disk);
		}
	}

	if (storm > 0.0) {
		float altitude = smoothstep(-0.07, 0.31, height);
		vec3 rain_haze = mix(vec3(0.55, 0.61, 0.68), vec3(0.18, 0.23, 0.34), night);
		paint = mix(paint, rain_haze, storm * (0.73 - 0.24 * altitude) * (1.0 - weights.z));
	}
	// L'éclairage et les reflets de la scène ne lisent pas la cubemap du ciel.
	float cloud_body = 0.0;
	if (show_clouds && !AT_CUBEMAP_PASS && procedural > 0.0 && height > CLOUD_HORIZON) {
		vec4 clouds = cloud_layer(EYEDIR, dusk, brush);
		clouds *= (1.0 - 0.66 * opening * lightward) * procedural * (1.0 - 0.87 * aurora);
		cloud_body = clouds.a;
		paint = paint * (1.0 - cloud_body) + clouds.rgb;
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

	// La trouée suit l'azimut solaire sur le front d'orage, sous le disque.
	float copper = sky_light_mix.z;
	if (copper > 0.0) {
		float x = EYEDIR.x - 0.54 * sun_direction.x;
		float y = elevations.x;
		float clouds = dot(paint, vec3(0.25, 0.58, 0.17));
		float slit = y - 0.055 - 0.084 * sun_direction.y - 0.23 * x + 0.12 * (clouds - 0.4);
		float gap = exp(-42.0 * x * x - 850.0 * slit * slit);
		float spill = exp(-19.0 * x * x - 42.0 * slit * slit);
		vec3 squall = mix(vec3(0.075, 0.067, 0.16), vec3(0.22, 0.36, 0.57), clouds);
		squall += vec3(0.88, 0.49, 0.27) * exp(-25.0 * max(y, 0.0));
		squall += vec3(1.0, 0.44, 0.16) * (0.50 * spill + 0.61 * gap);
		squall += vec3(0.33, 0.39, 0.34) * gap * gap;
		paint = mix(paint, pigment_rgb(squall), copper);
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
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// Garder la texture des hautes lumières autour des astres.
	paint *= 1.0 - 0.36 * smoothstep(0.04, 0.72, max(paint.r, max(paint.g, paint.b))) * (1.0 - sun_disk);
#endif
	COLOR = paint;
	if (!AT_CUBEMAP_PASS) {
		// Un rayon rasant traverse une plus grande épaisseur de brume.
		float distance_in_layer = HAZE_LAYER_HEIGHT / max(abs(sin(elevations.x)), 0.001);
		float beyond = max(0.0, distance_in_layer - landscape_haze_distances.x);
		// La brume s'accumule au-delà des reliefs visibles.
		float density = 1.0 - pow(1.0 - landscape_haze.a, 3.0);
		float haze = density * (1.0 - exp(-beyond / landscape_haze_distances.y));
		if (sandstorm > 0.0) {
			COLOR = mix(paint, dust_sky(EYEDIR), sandstorm);
			haze *= 1.0 - sandstorm * smoothstep(-0.06, 0.08, height);
		}
		FOG = vec4(landscape_haze.rgb, mix(haze, 1.0, gallery_depth));
	}
}
