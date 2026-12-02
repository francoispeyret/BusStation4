shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;
#include "res://view/coach_shadow.gdshaderinc"

// La projection et les passes d'ombres doivent utiliser la même caméra de jeu.
uniform float curvature = 0.00095;
uniform bool luminous = false;
uniform bool follows_course = true;
uniform sampler2D oil_brush : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
global uniform float course_paint_scroll;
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

vec3 painted_oil(vec3 base, vec3 point, vec3 normal) {
	vec3 axis = abs(normal);
	// Projeter la toile sur le plan de la face qui préserve le mieux les traces.
	vec2 plane = point.xz;
	if (axis.y < max(axis.x, axis.z)) {
		plane = axis.x > axis.z ? point.zy : point.xy;
	}
	vec2 crosswise = vec2(0.81 * plane.x - 0.59 * plane.y, 0.59 * plane.x + 0.81 * plane.y);
	// Le trait large reste lisible quand les stries fines se fondent en un pixel.
	const float average = 0.523;
	float stroke = texture(oil_brush, plane / 9.2).r - average;
	float bristles = texture(oil_brush, crosswise / 3.2 + vec2(0.37, 0.12)).r - average;
	return base * (1.0 + 1.04 * stroke + 0.46 * bristles);
}

vec3 painted_surface(vec3 base, vec3 point, float surface) {
	vec2 fibers = vec2(point.x + 0.52 * point.y, point.z + 0.51 * point.y - 0.26 * point.x);
	vec2 grain = fibers * vec2(7.5, 10.5);
	float tooth = (pigment_noise(grain) - 0.5) * pigment_coverage(grain);
	if (surface < 0.4) {
		// Les rehauts s'étirent en travers de l'eau et se rompent comme au pinceau sec.
		vec2 stroke = point.xz * vec2(0.23, 3.1);
		float glint = smoothstep(0.70, 0.90, pigment_noise(stroke)) * pigment_coverage(stroke);
		vec2 bands = point.xz * vec2(0.065, 0.71);
		float ripple = (pigment_noise(bands) - 0.5) * pigment_coverage(bands);
		return base * (1.0 + 0.24 * ripple + 0.08 * tooth) + glint * vec3(0.20, 0.29, 0.27);
	}
	vec2 washes = fibers * vec2(0.16, 0.46);
	float brush = (pigment_noise(washes) - 0.5) * pigment_coverage(washes);
	float spread = surface < 0.8 ? 0.25 : 0.09;
	return base * (1.0 + spread * (brush + 0.46 * tooth)) + brush * spread * vec3(0.055, 0.016, -0.024);
}

void vertex() {
	// La route défile autour du bus ; le pigment reste fixé à sa position sur le parcours.
	pigment_position = VERTEX;
	if (follows_course) {
		pigment_position.z -= course_paint_scroll;
	}
	vec2 forward = normalize(-MAIN_CAM_INV_VIEW_MATRIX[2].xz);
	float depth = dot(VERTEX.xz - MAIN_CAM_INV_VIEW_MATRIX[3].xz, forward);
	float beyond = max(0.0, depth - 24.0);
	VERTEX.y -= curvature * beyond * beyond;
	world_position = VERTEX;
}

void fragment() {
	vec3 paint = COLOR.rgb;
	if (!luminous) {
		// Alpha code le pigment opaque. 0,72 sélectionne l'essai des Collines.
		if (abs(COLOR.a - 0.72) < 0.04) {
			vec3 world_normal = mat3(INV_VIEW_MATRIX) * NORMAL;
			paint = painted_oil(paint, pigment_position, world_normal);
		} else {
			paint = painted_surface(paint, pigment_position, COLOR.a);
		}
		paint = clamp(paint, 0.0, 1.0);
	}
	if (!OUTPUT_IS_SRGB) {
		paint = mix(paint / 12.92, pow((paint + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), paint));
	}
	ROUGHNESS = 1.0;
	ALBEDO = luminous ? vec3(0.0) : paint * (1.0 - coach_shade(world_position, SCREEN_UV));
	EMISSION = luminous ? paint : vec3(0.0);
	float beyond = max(0.0, length(VERTEX) - landscape_haze_distances.x);
	float haze = landscape_haze.a * (1.0 - exp(-beyond / landscape_haze_distances.y));
	FOG = vec4(landscape_haze.rgb, haze);
}
