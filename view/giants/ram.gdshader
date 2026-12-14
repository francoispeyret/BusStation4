shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;

#include "res://view/biomes/course_projection.gdshaderinc"
#include "res://view/oil_brush.gdshaderinc"

global uniform float fixture_light;
uniform bool golden_wind = false;

void vertex() {
	VERTEX.y -= course_drop(VERTEX, MAIN_CAM_INV_VIEW_MATRIX);
}

void fragment() {
	vec3 paint = painted_oil(COLOR.rgb, UV2);
	if (!OUTPUT_IS_SRGB) {
		paint = mix(paint / 12.92, pow((paint + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), paint));
	}
	ALBEDO = paint * (golden_wind ? 0.1 : 0.82);
	ROUGHNESS = 1.0;
	// Un peu de lumière diffuse dans la laine, même à contre-jour.
	vec3 fill = mix(vec3(0.48, 0.44, 0.41), vec3(0.17, 0.17, 0.24), fixture_light);
	float sky = (mat3(INV_VIEW_MATRIX) * NORMAL).y;
	EMISSION = paint * (golden_wind ? vec3(1.0) : fill * (1.18 + 0.42 * sky));
	FOG = course_fog(VERTEX);
}
