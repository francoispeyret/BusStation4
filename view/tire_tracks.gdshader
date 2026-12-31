shader_type spatial;
render_mode world_vertex_coords, cull_disabled;

#include "res://view/biomes/course_projection.gdshaderinc"

uniform vec4 tint : source_color;

void vertex() {
	// Même caméra et même courbure que la chaussée.
	VERTEX.y -= course_drop(VERTEX, MAIN_CAM_INV_VIEW_MATRIX);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = tint.a;
	ROUGHNESS = 1.0;
}
