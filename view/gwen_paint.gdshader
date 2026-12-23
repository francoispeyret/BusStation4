shader_type spatial;
render_mode cull_disabled, specular_disabled;

#include "res://view/paint_light.gdshaderinc"

global uniform float fixture_light;
uniform float impact = 0.0;

void fragment() {
	vec3 base = pigment_rgb(COLOR.rgb);
	ALBEDO = base;
	// Garder les cernes et les dents de la scie lisibles sous les sapins.
	EMISSION = base * pigment_rgb(vec3(0.44, 0.44, 0.48)) * (1.0 - 0.72 * fixture_light);
	EMISSION += pigment_rgb(vec3(1.0, 0.31, 0.15)) * impact;
}
