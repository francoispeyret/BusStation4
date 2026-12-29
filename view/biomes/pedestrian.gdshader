shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_lambert_wrap, specular_disabled;

#include "res://view/biomes/course_projection.gdshaderinc"
#include "res://view/paint_light.gdshaderinc"

global uniform vec4 sky_light_mix;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;

void vertex() {
	VERTEX.y -= course_drop(VERTEX, MAIN_CAM_INV_VIEW_MATRIX);
}

void fragment() {
	// Recalculer les facettes après la déformation du squelette.
	vec3 face = cross(dFdx(VERTEX), dFdy(VERTEX));
	if (dot(face, face) > 0.0) {
		NORMAL = normalize(dot(face, VIEW) < 0.0 ? -face : face);
	}
	// Les textures peintes contiennent déjà des ombres. Conserver les détails
	// des tons foncés dans l'albédo, sans ajouter de lumière au matériau.
	vec3 cloth = texture(albedo_texture, UV).rgb;
	ALBEDO = mix(cloth, sqrt(cloth), 0.38) * pigment_rgb(predawn_shade(sky_light_mix.x * 0.4));
	ROUGHNESS = 1.0;
	FOG = course_fog(VERTEX);
}
