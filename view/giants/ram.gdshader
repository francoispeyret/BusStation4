shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;

#include "res://view/biomes/course_projection.gdshaderinc"
#include "res://view/oil_brush.gdshaderinc"

global uniform float fixture_light;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;
uniform bool golden_wind = false;

varying float elevation;

void vertex() {
	elevation = VERTEX.y;
	VERTEX.y -= course_drop(VERTEX, MAIN_CAM_INV_VIEW_MATRIX);
}

void fragment() {
	ROUGHNESS = 1.0;
	if (golden_wind) {
		vec3 gold = painted_oil(COLOR.rgb, UV2);
		if (!OUTPUT_IS_SRGB) {
			gold = mix(gold / 12.92, pow((gold + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), gold));
		}
		ALBEDO = gold * 0.1;
		EMISSION = gold;
	} else {
		vec3 wool = texture(albedo_texture, UV).rgb;
		ALBEDO = wool * 0.77;
		// Un peu de lumière diffuse dans la laine, même à contre-jour.
		vec3 fill = mix(vec3(0.50, 0.49, 0.52), vec3(0.23, 0.26, 0.37), fixture_light);
		float sky = (mat3(INV_VIEW_MATRIX) * NORMAL).y;
		// La lumière rasante du ciel dessine les boucles et la corne de nuit.
		float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
		EMISSION = wool * (fill * (1.18 + 0.42 * sky) + rim * fixture_light * vec3(0.20, 0.23, 0.36));
	}
	FOG = scenery_fog(VERTEX, elevation);
}
