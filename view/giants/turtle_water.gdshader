shader_type spatial;
render_mode world_vertex_coords, unshaded, cull_disabled, shadows_disabled;

#include "res://view/biomes/course_projection.gdshaderinc"

global uniform float fixture_light;

varying float elevation;

void vertex() {
	elevation = VERTEX.y;
	VERTEX.y -= course_drop(VERTEX, MAIN_CAM_INV_VIEW_MATRIX);
}

void fragment() {
	ALBEDO = COLOR.rgb * mix(vec3(1.0), vec3(0.48, 0.62, 0.83), fixture_light);
	ALPHA = COLOR.a;
	FOG = scenery_fog(VERTEX, elevation);
}
