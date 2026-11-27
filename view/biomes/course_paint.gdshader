shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;
#include "res://view/coach_shadow.gdshaderinc"

// La projection et les passes d'ombres doivent utiliser la même caméra de jeu.
uniform float curvature = 0.00095;
uniform bool luminous = false;
varying vec3 world_position;

void vertex() {
	vec2 forward = normalize(-MAIN_CAM_INV_VIEW_MATRIX[2].xz);
	float depth = dot(VERTEX.xz - MAIN_CAM_INV_VIEW_MATRIX[3].xz, forward);
	float beyond = max(0.0, depth - 24.0);
	VERTEX.y -= curvature * beyond * beyond;
	world_position = VERTEX;
}

void fragment() {
	vec3 paint = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		paint = mix(paint / 12.92, pow((paint + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), paint));
	}
	ROUGHNESS = 1.0;
	ALBEDO = luminous ? vec3(0.0) : paint * (1.0 - coach_shade(world_position, SCREEN_UV));
	EMISSION = luminous ? paint : vec3(0.0);
}
