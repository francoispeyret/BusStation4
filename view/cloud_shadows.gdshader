shader_type spatial;
render_mode world_vertex_coords, cull_disabled;

#include "res://view/cloud_light.gdshaderinc"

uniform float shadow_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec2 light_slope = vec2(0.0);
varying vec3 world_position;
const float CLOUD_SHADOW_SPREAD = 0.12;
const float CLOUD_SHADOW_DENSITY_BOOST = 0.65;

void vertex() {
	world_position = VERTEX;
}

void fragment() {
	// Remonter jusqu'à la nappe du ciel le long du rayon réellement projeté.
	float rise = CLOUD_LIGHT_HEIGHT - world_position.y;
	vec2 cloud_xz = world_position.xz + light_slope * rise;
	// Élargir la pénombre avec la hauteur de la nappe et l’inclinaison du rayon.
	float ray_length_scale = min(length(vec3(light_slope, 1.0)), 2.0);
	float footprint = CLOUD_LIGHT_HEIGHT * ray_length_scale * CLOUD_SHADOW_SPREAD;
	float coverage = cloud_shadow_coverage(cloud_xz, footprint);
	// Densifier les zones partiellement couvertes avant le fondu météo.
	coverage += CLOUD_SHADOW_DENSITY_BOOST * coverage * (1.0 - coverage);
	coverage *= shadow_strength;
	// Les 13 lectures couvrent tous les niveaux. Répartir aussi les cinq premières
	// pour éviter que le filtre tranche trop tôt sous une couverture partielle.
	uvec2 texel = uvec2(FRAGCOORD.xy);
	uint level = (2u * texel.x + 3u * texel.y) % 13u;
	// Un seuil commun à chaque niveau garde une couverture uniforme après filtrage.
	float threshold = (float(level) + 0.5) / 13.0;
	if (coverage <= threshold) {
		discard;
	}
}
