// Même courbure, lumière et transparence que les anneaux de turtle_water.
#include "res://view/biomes/course_projection.gdshaderinc"
#include "res://view/paint_light.gdshaderinc"

global uniform float fixture_light;
global uniform vec4 sky_light_mix;

vec3 drop_view(vec3 point, mat4 camera, mat4 view_transform) {
	point.y -= course_drop(point, camera);
	return (view_transform * vec4(point, 1.0)).xyz;
}

void fragment() {
	ALBEDO = COLOR.rgb * mix(vec3(1.0), vec3(0.48, 0.62, 0.83), fixture_light);
	ALBEDO *= predawn_fill(sky_light_mix.x);
	ALPHA = COLOR.a;
	FOG = course_fog(VERTEX);
}
