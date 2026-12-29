#include "res://view/oil_brush.gdshaderinc"
#include "res://view/retroreflection.gdshaderinc"
global uniform float course_paint_scroll;
#include "res://view/biomes/wind_waker_water.gdshaderinc"

#include "res://view/biomes/course_projection.gdshaderinc"

#include "res://view/light_gap.gdshaderinc"

#include "res://view/sea_caustics.gdshaderinc"

uniform bool luminous = false;
// Les signaux de circulation et panneaux de service restent lisibles en plein jour.
uniform bool always_lit = false;
uniform bool window_glass = false;
uniform float pigment_fill = 0.0;
global uniform float fixture_light;
global uniform float field_light;
global uniform float scenery_wind_time;
varying vec3 world_position;
varying vec3 pigment_position;
varying flat float signal_power;

float pigment_hash(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float pigment_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 f = fract(point);
	vec2 blend = f * f * (3.0 - 2.0 * f);
	float a = pigment_hash(cell);
	float b = pigment_hash(cell + vec2(1.0, 0.0));
	float c = pigment_hash(cell + vec2(0.0, 1.0));
	float d = pigment_hash(cell + vec2(1.0, 1.0));
	return mix(mix(a, b, blend.x), mix(c, d, blend.x), blend.y);
}

// Fondre les détails dès qu'ils deviennent plus petits que le pixel.
float pigment_coverage(vec2 point) {
	vec2 footprint = fwidth(point);
	return 1.0 - smoothstep(0.32, 1.05, max(footprint.x, footprint.y));
}

vec3 painted_surface(vec3 base, vec3 point, float surface) {
	vec2 fibers = vec2(point.x + 0.52 * point.y, point.z + 0.51 * point.y - 0.26 * point.x);
	vec2 grain = fibers * vec2(7.5, 10.5);
	float tooth = (pigment_noise(grain) - 0.5) * pigment_coverage(grain);
	vec2 washes = fibers * vec2(0.16, 0.46);
	float brush = (pigment_noise(washes) - 0.5) * pigment_coverage(washes);
	float spread = surface < 0.8 ? 0.25 : 0.09;
	return base * (1.0 + spread * (brush + 0.46 * tooth)) + brush * spread * vec3(0.055, 0.016, -0.024);
}

#ifdef ROAD_SURFACE
// L’abscisse vaut une largeur de voie. La terre rejoint le sol vers 90 cm.
// Le dernier filet de bitume reçoit les mêmes reflets que la chaussée.
vec3 painted_shoulder(vec3 ground, vec2 uv, vec3 point, out float asphalt_cover) {
	vec2 coarse = point.xz * vec2(0.82, 0.53);
	vec2 grain = point.xz * vec2(3.2, 4.0);
	float broad = (pigment_noise(coarse) - 0.5) * pigment_coverage(coarse);
	float fleck = (pigment_noise(grain) - 0.5) * pigment_coverage(grain);
	float aa = min(0.13, 0.65 * fwidth(uv.x));
	float edge = uv.x + 0.19 * broad + 0.13 * fleck;
	float snow = clamp(uv.y - 11.0, 0.0, 1.0);
	vec3 tint = mix(vec3(0.66, 0.53, 0.39), vec3(0.65, 0.73, 0.78), snow);
	vec3 soil = mix(tint, ground, 0.45) * (0.90 + 0.18 * fleck + 0.14 * broad);
	vec3 dust = mix(soil, ground, smoothstep(0.10 - aa, 0.25 + aa, edge));
	dust *= 0.92 + 0.08 * smoothstep(0.025, 0.09, uv.x);
	asphalt_cover = 1.0 - smoothstep(0.025 - aa, 0.07 + aa, uv.x + 0.024 * fleck + 0.02 * broad);
	vec3 base = mix(vec3(83.0, 83.0, 102.0), vec3(87.0, 100.0, 117.0), snow) / 255.0;
	return mix(dust, painted_surface(base, point, 1.0), asphalt_cover);
}

#include "res://view/biomes/road_lights.gdshaderinc"
#include "res://view/biomes/geode_water.gdshaderinc"

// Reflet du panorama en place, interrompu par des stries fixées au sol.
vec4 wet_asphalt(vec2 point, vec3 eye, float wetness, out vec3 streaks) {
	vec2 washes = point * vec2(0.76, 0.21);
	float pool = 0.5 + (pigment_noise(washes) - 0.5) * pigment_coverage(washes);
	vec2 strokes = point * vec2(1.3, 5.7) + vec2(0.0, point.x * 0.55);
	float ripple = (pigment_noise(strokes) - 0.5) * pigment_coverage(strokes);
	float ribbon = smoothstep(0.37, 0.68, pool + 0.52 * ripple);
	vec3 ray = normalize(vec3(-eye.x + 0.065 * ripple, max(0.02, eye.y + 0.14 * ripple), -eye.z));
	vec3 sky = sky_gradient(ray.y) * procedural_sky_weight(panorama_weights);
	sky += sample_sky_panorama(ray, sky_elevations(ray), panorama_weights, 2.4);
	float grazing = 1.0 - clamp(eye.y, 0.0, 1.0);
	float strength = (0.045 + 0.175 * ribbon) * (0.72 + 0.76 * grazing);
	sky = mix(sky, pigment_rgb(vec3(0.25, 0.22, 0.49)), geode_interior);
	vec3 tint = sky * vec3(0.86, 0.96, 1.0) + pigment_rgb(vec3(0.125, 0.155, 0.195));
	streaks = reflected_energy(wet_lights(world_position, eye, ripple) * (0.19 + 0.81 * ribbon)) * wetness;
	if (geode_interior > 0.0) {
		vec3 cave = geode_reflections(world_position, eye, ripple, 0.0);
		streaks += reflected_energy(cave * (0.25 + 0.52 * ribbon)) * wetness * geode_interior;
	}
	return vec4(tint * 1.11, strength * wetness);
}
#else
uniform vec2 boulevard_fade = vec2(0.0);
varying flat vec3 shop_front;
#endif

void vertex() {
#ifndef ROAD_SURFACE
	// La matrice de chaque bâtiment du MultiMesh est disponible au sommet.
	// Les boutiques du boulevard sont tournées d'un quart de tour.
	shop_front = vec3(0.0);
	if (boulevard_fade.y > 0.0 && fixture_light > 0.0 && abs(MODEL_MATRIX[2].x) > 1.0) {
		vec2 front = MODEL_MATRIX[3].xz - 0.46 * MODEL_MATRIX[2].xz;
		float depth = abs(CAMERA_POSITION_WORLD.z - front.y);
		shop_front = vec3(front, fixture_light * (1.0 - smoothstep(boulevard_fade.x, boulevard_fade.y, depth)));
	}
#endif
	signal_power = 1.0;
	if (abs(UV.y - 7.0) < 0.25) {
		// Les deux côtés du même carrefour suivent le temps de course et le même îlot.
		float block = floor((course_paint_scroll - MODEL_MATRIX[3].z) / 72.0);
		float phase = mod(scenery_wind_time + block * 3.0, 24.0);
		float channel = phase < 15.0 ? 2.0 : (phase < 18.0 ? 1.0 : 0.0);
		signal_power = abs(UV.x - channel) < 0.25 ? 1.0 : 0.035;
	}
	if (abs(UV.y - 6.0) < 0.25 && UV.x > 0.0) {
		vec2 root = MODEL_MATRIX[3].xz - vec2(0.0, course_paint_scroll);
		float bend = sin(1.75 * scenery_wind_time + dot(root, vec2(0.18, 0.11)));
		float gust = sin(0.47 * scenery_wind_time + dot(root, vec2(0.052, -0.07)));
		VERTEX.xz += UV.x * (vec2(0.68, 0.39) * bend + vec2(0.34, -0.48) * gust);
	}
	// La route défile autour du bus ; le pigment reste fixé à sa position sur le parcours.
	pigment_position = VERTEX - vec3(0.0, 0.0, course_paint_scroll);
	VERTEX.y -= course_drop(VERTEX, MAIN_CAM_INV_VIEW_MATRIX);
	world_position = VERTEX;
}

void fragment() {
#ifdef ROAD_SURFACE
	float asphalt_cover = abs(UV.y - 10.0) < 0.25 ? 1.0 : 0.0;
#endif
	vec3 paint = COLOR.rgb;
	vec3 sea_radiance = vec3(0.0);
	int water_profile = 0;
	if (!luminous) {
		// Alpha code le type de pigment sur le maillage opaque.
		if (COLOR.a < 0.4) {
			vec3 view_direction = normalize(CAMERA_POSITION_WORLD - world_position);
#ifdef ROAD_SURFACE
			water_profile = int(round(UV2.x));
			if (water_profile == 2) {
				sea_radiance = geode_mirror(world_position, view_direction, scenery_wind_time);
			} else
#endif
			{
				paint = wind_waker_water(water_profile, paint, pigment_position.xz, UV, scenery_wind_time, view_direction, sea_radiance);
			}
		} else if (abs(COLOR.a - 0.72) < 0.04) {
			paint = painted_oil(paint, UV2);
#ifdef ROAD_SURFACE
			// Au-delà, même le bord le plus irrégulier a rejoint le pigment du sol.
			if (UV.y > 10.5 && UV.y < 12.5 && UV.x < 0.55) {
				paint = painted_shoulder(paint, UV, pigment_position, asphalt_cover);
			}
#endif
		} else {
			paint = painted_surface(paint, pigment_position, COLOR.a);
		}
		paint = clamp(paint, 0.0, 1.0);
	}
	// Teintes du pigment avant le calcul des ombres. Épargner les marquages et les signaux.
	float forest = land_light.x;
	float mesa = land_light.y;
	float desert = land_light.z;
	float copper = sky_light_mix.z;
	float night_air = sky_light_mix.x;
	float city = sky_light_mix.w;
	float alpine = sky_light_mix.y;
	float whale = sea_light.z;
	float sun_pool = 0.0;
	bool marking = abs(UV.y - 9.0) < 0.25;
	if (!luminous && COLOR.a > 0.4 && (!marking || gap_projection.z > 0.0)) {
		// Fixer l'empreinte de la clairière avant la courbure visuelle de la route.
		vec3 point = world_position;
		point.y = mix(point.y, pigment_position.y, gap_projection.z);
		sun_pool = clearing(point);
	}
	if (!luminous && COLOR.a > 0.4 && !marking) {
		vec3 shade = vec3(1.0);
		shade *= mix(vec3(1.0), vec3(0.58, 0.76, 0.89), forest * (1.0 - sun_pool));
		shade *= predawn_shade(night_air);
		shade *= mix(vec3(1.0), vec3(0.45, 0.63, 0.82), city);
		shade *= mix(vec3(1.0), vec3(0.67, 0.82, 0.97), whale);
		shade *= mix(vec3(1.0), vec3(1.02, 0.78, 0.86), alpine);
		shade *= mix(vec3(1.0), vec3(0.93, 0.90, 0.94), mesa);
		shade *= mix(vec3(1.0), vec3(0.82, 0.76, 0.90), land_light.w * (1.0 - smoothstep(2.0, 7.0, pigment_position.y)));
#ifdef ROAD_SURFACE
		if (asphalt_cover < 0.5) {
			paint = mix(paint, vec3(1.0, 0.86, 0.66) * (0.19 + 0.76 * paint.r), 0.64 * desert);
		}
		paint *= mix(vec3(1.0 - 0.092 * sea_light.x), vec3(0.96, 0.98, 1.0), asphalt_cover);
#endif
		shade *= mix(vec3(1.0), vec3(0.58, 0.60, 0.79), copper * (1.0 - sun_pool));
		if (field_light > 0.001) {
			// De larges pans obliques sur les champs, les dunes et les toits.
			vec3 p = pigment_position;
			float fold = 0.057 * (p.z - 0.68 * p.x + 1.4 * p.y) + 0.64 * sin(0.083 * p.x + 0.027 * p.z);
			float cloud = smoothstep(-0.49, 0.24, sin(fold) + 0.34 * sin(2.6 * fold));
			float sun = smoothstep(0.18, 0.95, (mat3(INV_VIEW_MATRIX) * NORMAL).y);
			vec3 wash = mix(vec3(0.61, 0.73, 0.90), vec3(1.07, 1.01, 0.94), cloud * (0.55 + 0.45 * sun));
#ifdef ROAD_SURFACE
			wash = mix(wash, vec3(1.0), asphalt_cover * 0.91);
#endif
			shade *= mix(vec3(1.0), wash, field_light);
		}
		paint *= shade;
	}

	paint = pigment_rgb(paint);
	ROUGHNESS = 1.0;
	float lamp = luminous ? (always_lit ? 1.0 : fixture_light) : 0.0;
	if (marking) {
		lamp = 0.43 * reflected_headlights(world_position);
	} else if (luminous && abs(UV.y - 8.0) < 0.25) {
		lamp = reflected_headlights(world_position);
	}
	vec3 pane = pigment_rgb(vec3(0.32, 0.46, 0.50));
	bool pane_uv = UV.y >= 15.99 && UV.y <= 17.01;
	ALBEDO = (window_glass || pane_uv ? mix(pane, paint, 0.17) : paint) * (1.0 - lamp);
	vec3 light = paint;
	if (pane_uv) {
		vec2 uv = UV - vec2(0.0, 16.0);
		float storefront = 1.0 - smoothstep(3.35, 4.0, pigment_position.y);
		lamp *= mix(0.55, 1.0, storefront);
		light = mix(light, pigment_rgb(vec3(1.0, 0.60, 0.19)), storefront * 0.81);
		float footprint = max(fwidth(uv.x), 0.001);
		float mullion = (1.0 - smoothstep(0.012, 0.018 + footprint, abs(uv.x - 0.49)))
			* (1.0 - smoothstep(0.05, 0.24, footprint));
		light *= mix(vec3(1.0, 0.96, 0.86), vec3(0.72, 0.68, 0.67), smoothstep(0.52, 1.0, uv.y));
		light *= 1.0 - 0.70 * mullion;
	}
	EMISSION = light * lamp * signal_power;
	if (!luminous && COLOR.a > 0.4) {
		float surface_light = max(0.0, (mat3(INV_VIEW_MATRIX) * NORMAL).y);
		vec3 pale = mix(vec3(0.79, 0.365, 0.105), vec3(1.0, 0.72, 0.27), gap_projection.z);
#ifdef ROAD_SURFACE
		EMISSION += reflected_energy(vec3(0.048, 0.063, 0.095)) * asphalt_cover * (0.39 + forest * 0.65 + whale * 0.57);
#endif
		vec3 pool = pale * (0.105 + 0.41 * paint + 0.102 * forest);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
		pool *= 1.35 + 0.41 * copper;
#endif
		EMISSION += reflected_energy(pool) * sun_pool * (0.3 + 0.7 * surface_light);
#ifndef ROAD_SURFACE
		// Garder la couleur de la branche dans les ombres, puis laisser les phares prendre le relais.
		if (pigment_fill > 0.0) {
			EMISSION += pigment_rgb(COLOR.rgb * pigment_fill * (1.0 - 0.45 * fixture_light));
		}
		// Réverbération de la vitrine sur sa façade, avant la courbure du sol.
		if (shop_front.z > 0.0) {
			vec3 delta = vec3(world_position.xz - shop_front.xy, pigment_position.y - 2.0);
			float bounce = 1.0 - smoothstep(1.0, 9.0, length(delta));
			EMISSION += paint * vec3(0.90, 0.34, 0.095) * bounce * shop_front.z;
		}
		// Réverbération du sous-bois. Garder les facettes de l'écorce dans la pénombre.
		EMISSION += forest * reflected_energy(vec3(0.023, 0.041, 0.045) + vec3(0.31, 0.21, 0.14) * paint);
#endif
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
		// Réflexion du ciel sur les faces tournées vers le haut, sans griser les troncs.
		vec3 skylight = vec3(0.002, 0.008, 0.013) * (city + whale + forest);
		skylight += vec3(0.009, 0.005, 0.019) * (night_air + land_light.w + copper);
		EMISSION += skylight * (0.32 + 0.68 * surface_light);
		// Détacher la silhouette des bâtiments du ciel et les piétons des vitrines.
		float shade_fill = max(city, fixture_light);
		EMISSION += vec3(0.003, 0.006, 0.012) * shade_fill * (1.0 - 0.61 * surface_light);
		EMISSION += vec3(0.002, 0.004, 0.009) * (forest + field_light + mesa) * (1.0 - paint.r);
#endif
		EMISSION += predawn_bounce(night_air);
		EMISSION += pigment_rgb(vec3(0.012, 0.036, 0.064)) * city;
		EMISSION += reflected_energy(vec3(0.062, 0.009, 0.037)) * copper * paint.r;
		EMISSION += reflected_energy(vec3(0.10, 0.088, 0.16)) * alpine * paint;
	}

#ifdef ROAD_SURFACE
	EMISSION += reflected_energy(boulevard_light(world_position));
	// Le poids du panorama pluvieux suit l’orage et s’efface sous la neige.
	float wetness = max(panorama_weights.z, geode_interior * 0.83) * asphalt_cover;
	if (wetness > 0.001) {
		vec3 eye = normalize(CAMERA_POSITION_WORLD - world_position);
		vec3 streaks;
		vec4 sheen = wet_asphalt(pigment_position.xz, eye, wetness, streaks);
		ALBEDO *= (1.0 - 0.19 * wetness) * (1.0 - 0.60 * sheen.a);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
		// Le ciel n’occupe qu’une mince couche entre les stries de la chaussée.
		sheen.a *= mix(0.64, 1.12, city);
		sheen.rgb *= mix(vec3(1.0), vec3(0.57, 0.87, 1.47), city);
		streaks *= 1.0 + 0.36 * city;
#endif
		EMISSION += sheen.a * sheen.rgb + streaks;
	}
	if (headlight_origin.w > 0.0 && asphalt_cover > 0.0) {
		EMISSION += reflected_energy(vec3(0.37, 0.20, 0.053)) * twin_beams(world_position) * asphalt_cover;
	}
#endif
	if (water_profile != 0) {
		EMISSION += sea_radiance;
	} else if (COLOR.a < 0.4 && !luminous && sea_light.x + sea_light.y > 0.0) {
		vec2 p = pigment_position.xz;
		float wake = sea_caustics(p * vec2(1.37, 4.12), scenery_wind_time);
		float eddy = sin(0.22 * p.y + 0.094 * p.x + 1.5 * sin(0.126 * p.x + scenery_wind_time * 0.26));
		float shoal = smoothstep(0.42, 0.98, eddy);
		shoal *= smoothstep(0.15, 0.74, pigment_noise(p * vec2(0.16, 0.22)));
		float glint = wake * shoal * (1.0 - smoothstep(50.0, 170.0, length(VERTEX)));
		vec3 nacre = vec3(1.0, 0.86, 0.66) * sea_light.x;
		vec3 blue = vec3(0.04, 0.83, 0.76) * sea_light.y;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
		EMISSION += sea_radiance + vec3(0.002, 0.005, 0.016) * sea_light.y * fixture_light;
#endif
		EMISSION += glint * reflected_energy(nacre * 0.39 + blue * (0.27 + whale * 0.42));
		EMISSION += whale * reflected_energy((0.016 + 0.081 * shoal) * blue);
		ALBEDO *= mix(vec3(1.0), vec3(0.19, 0.50, 0.66), whale);
	}

	FOG = course_fog(VERTEX);
}
