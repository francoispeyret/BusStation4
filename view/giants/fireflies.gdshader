shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform;

#include "res://view/biomes/course_projection.gdshaderinc"

global uniform float scenery_wind_time;
varying float glow;

void vertex() {
	float id = float(INSTANCE_ID);
	float t = scenery_wind_time * (0.65 + 0.4 * fract(id * 0.61));
	vec3 center = MODEL_MATRIX[3].xyz;
	center += vec3(cos(t + id), 0.72 * sin(t * 1.4 + id), sin(t + id));
	float elevation = center.y;
	center.y -= course_drop(center, MAIN_CAM_INV_VIEW_MATRIX);
	vec3 point = (VIEW_MATRIX * vec4(center, 1.0)).xyz;
	glow = smoothstep(0.0, 0.85, sin(t * 2.0 + id * 1.4)) * (1.0 - scenery_fog(point, elevation).a);
	VERTEX = point + vec3(VERTEX.xy * (0.85 + 0.6 * fract(id * 0.53)), 0.0);
}

void fragment() {
	float r = length(UV - 0.5);
	float core = 1.0 - smoothstep(0.03, 0.14, r);
	ALBEDO = mix(vec3(1.0, 0.48, 0.04), vec3(1.0, 0.91, 0.47), core);
	ALPHA = glow * (core + 0.38 * exp(-12.0 * r));
}
