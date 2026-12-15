#include "res://view/oil_brush.gdshaderinc"
#include "res://view/retroreflection.gdshaderinc"
#include "res://view/biomes/wind_waker_water.gdshaderinc"

#include "res://view/biomes/course_projection.gdshaderinc"

uniform bool luminous = false;
// Les signaux de circulation et panneaux de service restent lisibles en plein jour.
uniform bool always_lit = false;
uniform bool window_glass = false;
global uniform float fixture_light;
global uniform vec3 scenery_haze;
global uniform float course_paint_scroll;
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
	bool snow = uv.y > 11.5;
	vec3 tint = snow ? vec3(0.65, 0.73, 0.78) : vec3(0.66, 0.53, 0.39);
	vec3 soil = mix(tint, ground, 0.45) * (0.90 + 0.18 * fleck + 0.14 * broad);
	vec3 dust = mix(soil, ground, smoothstep(0.10 - aa, 0.25 + aa, edge));
	dust *= 0.92 + 0.08 * smoothstep(0.025, 0.09, uv.x);
	asphalt_cover = 1.0 - smoothstep(0.025 - aa, 0.07 + aa, uv.x + 0.024 * fleck + 0.02 * broad);
	vec3 base = (snow ? vec3(87.0, 100.0, 117.0) : vec3(83.0, 83.0, 102.0)) / 255.0;
	return mix(dust, painted_surface(base, point, 1.0), asphalt_cover);
}

// Reflet du panorama en place, interrompu par des stries fixées au sol.
vec4 wet_asphalt(vec2 point, vec3 eye, float wetness) {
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
	vec3 tint = sky * vec3(0.86, 0.96, 1.0) + vec3(0.125, 0.155, 0.195);
	return vec4(tint * 1.24, strength * wetness);
}
#endif

void vertex() {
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
	if (!luminous) {
		// Alpha code le type de pigment sur le maillage opaque.
		if (COLOR.a < 0.4) {
			vec3 view_direction = normalize(CAMERA_POSITION_WORLD - world_position);
			paint = wind_waker_water(paint, pigment_position.xz, UV, scenery_wind_time, view_direction, OUTPUT_IS_SRGB);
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
	if (!OUTPUT_IS_SRGB) {
		paint = mix(paint / 12.92, pow((paint + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), paint));
	}
	ROUGHNESS = 1.0;
	float lamp = luminous ? (always_lit ? 1.0 : fixture_light) : 0.0;
	if (abs(UV.y - 9.0) < 0.25) {
		lamp = 0.43 * reflected_headlights(world_position);
	} else if (luminous && abs(UV.y - 8.0) < 0.25) {
		lamp = reflected_headlights(world_position);
	}
	vec3 pane = OUTPUT_IS_SRGB ? vec3(0.32, 0.46, 0.50) : vec3(0.084, 0.18, 0.214);
	bool pane_uv = UV.y >= 15.99 && UV.y <= 17.01;
	ALBEDO = (window_glass || pane_uv ? mix(pane, paint, 0.17) : paint) * (1.0 - lamp);
	vec3 light = paint;
	if (pane_uv) {
		vec2 uv = UV - vec2(0.0, 16.0);
		float footprint = max(fwidth(uv.x), 0.001);
		float mullion = (1.0 - smoothstep(0.012, 0.018 + footprint, abs(uv.x - 0.49)))
			* (1.0 - smoothstep(0.05, 0.24, footprint));
		light *= mix(vec3(1.0, 0.96, 0.86), vec3(0.72, 0.68, 0.67), smoothstep(0.52, 1.0, uv.y));
		light *= 1.0 - 0.70 * mullion;
	}
	EMISSION = light * lamp * signal_power;
#ifdef ROAD_SURFACE
	// Le poids du panorama pluvieux suit l’orage et s’efface sous la neige.
	float wetness = panorama_weights.z * asphalt_cover;
	if (wetness > 0.001) {
		vec3 eye = normalize(CAMERA_POSITION_WORLD - world_position);
		vec4 sheen = wet_asphalt(pigment_position.xz, eye, wetness);
		ALBEDO *= (1.0 - 0.12 * wetness) * (1.0 - 0.60 * sheen.a);
		EMISSION += sheen.a * sheen.rgb;
	}
#endif
	// Laisser les panneaux, les signaux et la chaussée au voile du jeu.
	bool scenery = curvature > 0.0 && !always_lit && abs(UV.y - 7.0) > 0.25;
#ifdef ROAD_SURFACE
	scenery = scenery && (UV.y < 8.5 || UV.y > 10.5);
#endif
	FOG = depth_fog(VERTEX, scenery ? scenery_haze : vec3(landscape_haze_distances, landscape_haze.a));
}
