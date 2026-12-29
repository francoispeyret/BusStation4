shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;

#include "res://view/biomes/course_projection.gdshaderinc"
#include "res://view/paint_light.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;
global uniform vec4 sky_light_mix;
varying vec3 local;

void vertex() {
	local = transpose(mat3(MODEL_MATRIX)) * (VERTEX - MODEL_MATRIX[3].xyz);
	VERTEX.y -= course_drop(VERTEX, MAIN_CAM_INV_VIEW_MATRIX);
}

void fragment() {
	vec3 face = cross(dFdx(VERTEX), dFdy(VERTEX));
	if (dot(face, face) > 0.0) {
		NORMAL = normalize(dot(face, VIEW) < 0.0 ? -face : face);
	}
	vec3 coat = texture(albedo_texture, UV).rgb;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float open_wing = smoothstep(3.2, 8.5, local.x);
	float wrap = 1.0 - smoothstep(-6.3, -3.2, local.x);
	// Les plages sombres des doigts arrêtent la transmission. Conserver
	// toute la gamme de la texture, de l’ambre au violet de l’extrémité.
	float light = max(coat.r, coat.b);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	light *= light;
#endif
	float thin = smoothstep(0.048, 0.32, light) * open_wing;
	vec3 cyan = vec3(0.21, 0.75, 1.0);
	vec3 violet = vec3(0.53, 0.29, 1.0);
	vec3 glow = mix(violet, cyan, smoothstep(8.0, 26.0, local.x));
	vec3 dark_side = mix(vec3(1.0), vec3(0.17, 0.29, 0.49), wrap);
	ALBEDO = coat * dark_side * 0.62;
	ROUGHNESS = 1.0;
	EMISSION = coat * dark_side * 0.63;
	EMISSION += thin * (coat * 0.78 + reflected_energy(glow * (0.32 + 0.29 * edge)));
	EMISSION += reflected_energy(vec3(0.21, 0.17, 0.46) * edge * wrap);
	shade_inhabitant(sky_light_mix.x, ALBEDO, EMISSION);
	FOG = course_fog(VERTEX);
}
