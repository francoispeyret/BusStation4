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
	// Chacun des 13 texels du filtre Compatibility reçoit un niveau différent.
	uvec2 texel = uvec2(FRAGCOORD.xy);
	uint level = (texel.x + 5u * texel.y) % 13u;
	// Décaler les seuils dans chaque niveau pour fondre la couverture sans bandes.
	uint hash = texel.x * 374761393u + texel.y * 668265263u;
	hash = (hash ^ (hash >> 13u)) * 1274126177u;
	float offset = float(hash & 255u) / 256.0;
	float threshold = (float(level) + offset) / 13.0;
	if (coverage <= threshold) {
		discard;
	}
}
