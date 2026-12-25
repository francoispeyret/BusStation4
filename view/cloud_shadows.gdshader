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
	float coverage = projected_cloud_shadow(world_position, light_slope) * shadow_strength;
	uvec2 texel = uvec2(FRAGCOORD.xy);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Les 13 lectures couvrent tous les niveaux. Répartir aussi les cinq premières
	// pour éviter que le filtre tranche trop tôt sous une couverture partielle.
	uint level = (2u * texel.x + 3u * texel.y) % 13u;
	// Un seuil commun à chaque niveau garde une couverture uniforme après filtrage.
	float threshold = (float(level) + 0.5) / 13.0;
#else
	// Le noyau tournant de Forward+ demande un motif régulier dans les deux axes.
	uvec2 bits = uvec2(texel.x ^ texel.y, texel.y);
	uint low = 2u * (bits.x & 1u) + (bits.y & 1u);
	uint high = (bits.x & 2u) + ((bits.y >> 1u) & 1u);
	float threshold = (float(4u * low + high) + 0.5) / 16.0;
#endif
	if (coverage <= threshold) {
		discard;
	}
}
