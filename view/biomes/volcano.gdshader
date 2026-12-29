shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://view/biomes/course_projection.gdshaderinc"
#include "res://view/paint_light.gdshaderinc"

global uniform float fixture_light;

void fragment() {
	vec3 rock = pigment_rgb(COLOR.rgb);
	ALBEDO = rock;
	ROUGHNESS = 1.0;
	float lava = smoothstep(0.25, 0.47, COLOR.r - COLOR.b);
	EMISSION = rock * (0.50 - 0.29 * fixture_light) + vec3(1.0, 0.28, 0.04) * lava;
	FOG = course_fog(VERTEX);
}
