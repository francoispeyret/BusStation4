shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;

uniform float road_wetness : hint_range(0.0, 1.0) = 0.0;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
#define ROAD_REFLECTIONS
#endif
#include "res://view/biomes/course_paint.gdshaderinc"

const vec3 SHADOW_TINT_SRGB = vec3(65.0, 54.0, 77.0) / 255.0; // #41364D
const vec3 LUMINANCE_WEIGHTS = vec3(0.2126, 0.7152, 0.0722);
const float SHADOW_CONTRAST_REDUCTION = 0.25;

float diffuse_fresnel(float cosine) {
	float edge = 1.0 - cosine;
	float edge_squared = edge * edge;
	return edge_squared * edge_squared * edge;
}

vec3 to_display_srgb(vec3 color) {
	return mix(12.92 * color, 1.055 * pow(color, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), color));
}

vec3 from_display_srgb(vec3 color) {
	return mix(color / 12.92, pow((color + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), color));
}

void light() {
	// Reprendre le diffus de Burley du matériau commun sur le sol éclairé.
	float light_cosine = max(dot(NORMAL, LIGHT), 0.0);
	float view_cosine = max(dot(NORMAL, VIEW), 0.0001);
	vec3 half_vector = LIGHT + VIEW;
	half_vector *= inversesqrt(max(dot(half_vector, half_vector), 0.0001));
	float half_cosine = max(dot(half_vector, LIGHT), 0.0);
	float grazing = 2.0 * half_cosine * half_cosine * ROUGHNESS - 0.5;
	float diffuse = (1.0 + grazing * diffuse_fresnel(light_cosine))
			* (1.0 + grazing * diffuse_fresnel(view_cosine)) * light_cosine / PI;

	vec3 lit = LIGHT_COLOR * diffuse;
	vec3 direct = lit * ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL && ATTENUATION < 1.0) {
		// Réduire l’écart de luminance visible tout en conservant le pigment du sol.
		vec3 lit_srgb = to_display_srgb(lit * ALBEDO);
		vec3 shadow_srgb = to_display_srgb(direct * ALBEDO);
		float gap = dot(lit_srgb - shadow_srgb, LUMINANCE_WEIGHTS);
		vec3 tint = SHADOW_TINT_SRGB * sqrt(ALBEDO);
		float strength = SHADOW_CONTRAST_REDUCTION * gap
				/ max(dot(tint, LUMINANCE_WEIGHTS), 0.0001);
		direct = from_display_srgb(shadow_srgb + tint * strength) / max(ALBEDO, vec3(0.0001));
	}
	DIFFUSE_LIGHT += direct;
	#ifdef ROAD_REFLECTIONS
	// Les lampadaires et phares sont des sources ponctuelles, absentes de la texture des SSR.
	if (!LIGHT_IS_DIRECTIONAL && ROUGHNESS < 1.0 && light_cosine > 0.0) {
		float gloss = 1.0 - ROUGHNESS;
		float highlight = pow(max(dot(NORMAL, half_vector), 0.0), mix(8.0, 60.0, gloss));
		SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * (0.32 * gloss * gloss * highlight);
	}
	#endif
}
