shader_type spatial;
render_mode world_vertex_coords, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://view/biomes/course_projection.gdshaderinc"
#include "res://view/paint_light.gdshaderinc"

global uniform float fixture_light;

const vec3 SPECTRUM[6] = {
	vec3(1.0, 0.38, 0.46), vec3(1.0, 0.66, 0.21), vec3(1.0, 0.94, 0.49),
	vec3(0.28, 1.0, 0.64), vec3(0.19, 0.72, 1.0), vec3(0.76, 0.49, 1.0)
};

void vertex() {
	VERTEX.y -= course_drop(VERTEX, MAIN_CAM_INV_VIEW_MATRIX);
}

void fragment() {
	float band = clamp(5.0 * UV.x, 0.0, 5.0);
	int i = int(band);
	ALBEDO = pigment_rgb(mix(SPECTRUM[i], SPECTRUM[min(i + 1, 5)], fract(band)));
	float edge = smoothstep(0.0, 0.24, min(UV.x, 1.0 - UV.x));
	float arc = smoothstep(0.0, 0.29, UV.y) * (1.0 - smoothstep(0.46, 1.0, UV.y));
	ALPHA = 0.57 * edge * arc * (1.0 - fixture_light);
	FOG = course_fog(VERTEX);
}
