shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;

#include "res://view/biomes/course_projection.gdshaderinc"

global uniform float fixture_light;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;

void vertex() {
	VERTEX.y -= course_drop(VERTEX, MAIN_CAM_INV_VIEW_MATRIX);
}

void fragment() {
	// Retrouver la facette après les déformations du squelette et de la route.
	vec3 face = cross(dFdx(VERTEX), dFdy(VERTEX));
	// Le pelage est visible des deux côtés. Orienter la face vers la caméra.
	if (dot(face, face) > 0.0) {
		NORMAL = normalize(dot(face, VIEW) < 0.0 ? -face : face);
	}
	vec3 coat = texture(albedo_texture, UV).rgb;
	ROUGHNESS = 1.0;
	ALBEDO = coat * 0.80;
	// Préserver le contour sombre à contre-jour et au clair de lune.
	float sky = (mat3(INV_VIEW_MATRIX) * NORMAL).y;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 fill = mix(vec3(0.60, 0.56, 0.57), vec3(0.39, 0.40, 0.53), fixture_light);
	EMISSION = coat * fill * (1.15 + sky * 0.32) + rim * fixture_light * vec3(0.075, 0.08, 0.14);
	FOG = course_fog(VERTEX);
}
