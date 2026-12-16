shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://view/biomes/course_projection.gdshaderinc"

varying float elevation;

void vertex() {
	elevation = VERTEX.y;
	VERTEX.y -= course_drop(VERTEX, MAIN_CAM_INV_VIEW_MATRIX);
}

void fragment() {
	ALBEDO = vec3(0.036, 0.016, 0.06);
	ALPHA = COLOR.a * (1.0 - smoothstep(0.0, 1.0, length(UV))) * (1.0 - scenery_fog(VERTEX, elevation).a);
}
