shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

#include "res://view/paint_light.gdshaderinc"
#include "res://view/light_gap.gdshaderinc"
global uniform vec4 sky_light_mix;
global uniform vec4 sea_light;
global uniform vec4 land_light;
uniform float opacity = 0.0;

void fragment() {
	vec3 n = mat3(INV_VIEW_MATRIX) * NORMAL;
	vec3 point = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float roof = smoothstep(0.24, 0.91, n.y);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float pool = 0.0;
	if (land_light.x + sky_light_mix.z > 0.001) {
		vec2 openings = clearing(point);
		pool = openings.x + openings.y;
	}
	float warm = 0.50 * sky_light_mix.x + 0.18 * sky_light_mix.w + 0.26 * sea_light.z;
	warm += 0.21 * pool + 0.08 * land_light.x;
	vec3 bounce = vec3(1.0, 0.60, 0.26) * (roof + 0.44 * edge) * warm;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	bounce *= 1.24;
	// Fin liseré froid du ciel sur les flancs et les arêtes dans l’ombre.
	bounce += vec3(0.031, 0.062, 0.109) * (0.62 + edge) * (1.0 - roof);
#endif
	ALBEDO = reflected_energy(bounce * (0.25 + 0.75 * COLOR.rgb));
	ALPHA = opacity;
}
