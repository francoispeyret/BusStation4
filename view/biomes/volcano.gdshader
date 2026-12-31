shader_type spatial;
render_mode cull_back, depth_draw_always, depth_prepass_alpha, specular_disabled;
#include "res://view/biomes/course_projection.gdshaderinc"
#include "res://view/paint_light.gdshaderinc"

global uniform float fixture_light;
instance uniform float volcano_presence = 1.0;

void fragment() {
	ALPHA = volcano_presence;
	vec3 rock = pigment_rgb(COLOR.rgb);
	ALBEDO = rock;
	ROUGHNESS = 1.0;
	float lava = smoothstep(0.25, 0.47, COLOR.r - COLOR.b);
	EMISSION = rock * (0.50 - 0.29 * fixture_light) + vec3(1.0, 0.28, 0.04) * lava;
	FOG = course_fog(VERTEX);
	FOG.a = mix(1.0, FOG.a, volcano_presence);
}
