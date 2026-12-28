shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;

#include "res://view/biomes/course_projection.gdshaderinc"
#include "res://view/paint_light.gdshaderinc"

global uniform vec4 sky_light_mix;
global uniform float fixture_light;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;
uniform bool underside = false;

void vertex() {
	VERTEX.y -= course_drop(VERTEX, MAIN_CAM_INV_VIEW_MATRIX);
}

void fragment() {
	vec3 face = cross(dFdx(VERTEX), dFdy(VERTEX));
	if (dot(face, face) > 0.0) {
		NORMAL = normalize(dot(face, VIEW) < 0.0 ? -face : face);
	}
	vec3 paint = texture(albedo_texture, UV).rgb;
	if (underside) {
		// Écarter les pattes peintes sur le dessin du revers. Les six
		// vraies pattes restent solidaires du thorax pendant le battement.
		paint = mix(pigment_rgb(vec3(0.51, 0.045, 0.12)), paint, COLOR.r);
	} else {
		// La teinte des écailles change avec l’incidence sur la membrane.
		float sheen = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.7);
		float chroma = max(paint.b, paint.r) - min(paint.r, paint.g);
		paint = mix(paint, paint.brg, 0.45 * sheen * smoothstep(0.05, 0.58, chroma));
	}
	ALBEDO = paint * 0.59;
	ROUGHNESS = 1.0;
	EMISSION = paint * mix(0.73, 0.55, fixture_light);
	shade_inhabitant(sky_light_mix.x, ALBEDO, EMISSION);
	FOG = course_fog(VERTEX);
}
