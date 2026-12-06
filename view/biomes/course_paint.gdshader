shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;
#include "res://view/coach_shadow.gdshaderinc"
#include "res://view/oil_brush.gdshaderinc"
#include "res://view/biomes/wind_waker_water.gdshaderinc"

// La projection et les passes d'ombres doivent utiliser la même caméra de jeu.
uniform float curvature = 0.00095;
uniform bool luminous = false;
global uniform float course_paint_scroll;
global uniform float scenery_wind_time;
global uniform vec4 landscape_haze;
// Début du voile et longueur d’atténuation, en mètres depuis la caméra.
global uniform vec2 landscape_haze_distances;
varying vec3 world_position;
varying vec3 pigment_position;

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

void vertex() {
	if (abs(UV.y - 6.0) < 0.25 && UV.x > 0.0) {
		vec2 root = MODEL_MATRIX[3].xz - vec2(0.0, course_paint_scroll);
		float bend = sin(1.75 * scenery_wind_time + dot(root, vec2(0.18, 0.11)));
		float gust = sin(0.47 * scenery_wind_time + dot(root, vec2(0.052, -0.07)));
		VERTEX.xz += UV.x * (vec2(0.68, 0.39) * bend + vec2(0.34, -0.48) * gust);
	}
	// La route défile autour du bus ; le pigment reste fixé à sa position sur le parcours.
	pigment_position = VERTEX - vec3(0.0, 0.0, course_paint_scroll);
	vec2 forward = normalize(-MAIN_CAM_INV_VIEW_MATRIX[2].xz);
	float depth = dot(VERTEX.xz - MAIN_CAM_INV_VIEW_MATRIX[3].xz, forward);
	float beyond = max(0.0, depth - 24.0);
	VERTEX.y -= curvature * beyond * beyond;
	world_position = VERTEX;
}

void fragment() {
	vec3 paint = COLOR.rgb;
	if (!luminous) {
		// Alpha code le type de pigment sur le maillage opaque.
		if (COLOR.a < 0.4) {
			vec3 view_direction = normalize(CAMERA_POSITION_WORLD - world_position);
			paint = wind_waker_water(paint, pigment_position.xz, UV, scenery_wind_time, view_direction, OUTPUT_IS_SRGB);
		} else if (abs(COLOR.a - 0.72) < 0.04) {
			paint = painted_oil(paint, UV2);
			if (UV.y > 10.5 && UV.y < 12.5) {
				// Prolonger la teinte de la chaussée sous l'accotement peint.
				vec3 asphalt = (UV.y > 11.5 ? vec3(87.0, 100.0, 117.0) : vec3(83.0, 83.0, 102.0)) / 255.0;
				vec3 road = painted_surface(asphalt, pigment_position, 1.0);
				paint = mix(road, paint, smoothstep(0.0, 1.0, UV.x));
			}
		} else {
			paint = painted_surface(paint, pigment_position, COLOR.a);
		}
		paint = clamp(paint, 0.0, 1.0);
	}
	if (!OUTPUT_IS_SRGB) {
		paint = mix(paint / 12.92, pow((paint + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), paint));
	}
	ROUGHNESS = 1.0;
	// La prairie reçoit une lumière fixe et les terres arides restent dans l’ombre.
	float permanent_light = UV.y > 12.5 && UV.y < 13.5 ? UV.x : 0.0;
	float meadow = max(0.0, -permanent_light);
	float badlands = max(0.0, permanent_light);
	float sunlight = 1.0 - 0.82 * meadow - 0.94 * badlands;
	ALBEDO = luminous ? vec3(0.0) : paint * sunlight * (1.0 - coach_shade(world_position, SCREEN_UV));
	EMISSION = luminous ? paint : paint * (0.82 * meadow + 0.44 * badlands);
	float beyond = max(0.0, length(VERTEX) - landscape_haze_distances.x);
	float haze = landscape_haze.a * (1.0 - exp(-beyond / landscape_haze_distances.y));
	FOG = vec4(landscape_haze.rgb, haze);
}
