shader_type spatial;
render_mode world_vertex_coords, cull_disabled;

#include "res://view/cloud_light.gdshaderinc"

uniform float shadow_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec2 light_slope = vec2(0.0);
varying vec3 world_position;

void vertex() {
	world_position = VERTEX;
}

void fragment() {
	// Remonter jusqu'à la nappe du ciel le long du rayon réellement projeté.
	float rise = CLOUD_LIGHT_HEIGHT - world_position.y;
	vec2 cloud_xz = world_position.xz + light_slope * rise;
	float coverage = cloud_coverage(cloud_xz) * shadow_strength;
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
