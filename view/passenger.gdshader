shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;

#include "res://view/biomes/course_projection.gdshaderinc"

global uniform float fixture_light;
uniform float daylight_fill = 0.48;
// Les voyageurs des arrêts et les obstacles restent dans le plan de la route.
uniform bool scenery = false;

varying float elevation;

void vertex() {
	elevation = VERTEX.y;
	VERTEX.y -= course_drop(VERTEX, MAIN_CAM_INV_VIEW_MATRIX);
	// Les couleurs de sommets des personnages glTF sont en espace linéaire.
	if (OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(COLOR.rgb * 12.92, 1.055 * pow(COLOR.rgb, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), COLOR.rgb));
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	// Éclaircir les silhouettes sous l'abri, laisser le lampadaire prendre le relais la nuit.
	EMISSION = COLOR.rgb * mix(daylight_fill, 0.15, fixture_light);
	FOG = scenery ? scenery_fog(VERTEX, elevation) : course_fog(VERTEX);
}
