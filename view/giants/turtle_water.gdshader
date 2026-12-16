shader_type spatial;
render_mode world_vertex_coords, unshaded, cull_disabled, shadows_disabled;

#include "res://view/biomes/course_projection.gdshaderinc"
#include "res://view/paint_light.gdshaderinc"

global uniform float fixture_light;
global uniform vec4 sky_light_mix;

void vertex() {
	VERTEX.y -= course_drop(VERTEX, MAIN_CAM_INV_VIEW_MATRIX);
}

void fragment() {
	ALBEDO = COLOR.rgb * mix(vec3(1.0), vec3(0.48, 0.62, 0.83), fixture_light);
	ALBEDO *= predawn_fill(sky_light_mix.x);
	ALPHA = COLOR.a;
	FOG = course_fog(VERTEX);
}
