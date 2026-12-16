shader_type spatial;
render_mode world_vertex_coords, unshaded, cull_disabled, shadows_disabled, depth_draw_never;

#include "res://view/biomes/course_projection.gdshaderinc"
#include "res://view/paint_light.gdshaderinc"

global uniform float fixture_light;
global uniform vec4 sky_light_mix;
global uniform float scenery_wind_time;
varying float phase;

varying float elevation;

void vertex() {
	elevation = VERTEX.y;
	VERTEX.y -= course_drop(VERTEX, MAIN_CAM_INV_VIEW_MATRIX);
	phase = scenery_wind_time * 1.7 + float(INSTANCE_ID) * 1.24;
	vec2 p = (UV - 0.5) * 6.8;
	float surge = sin(3.2 * p.x + phase) * cos(4.1 * p.y - phase * 0.5);
	VERTEX.y += (0.32 + 0.32 * surge) * (1.0 - smoothstep(0.9, 1.8, length(p)));
}

void fragment() {
	vec2 p = (UV - 0.5) * 6.8;
	float swell = sin(3.2 * p.x + phase) * cos(4.1 * p.y - phase * 0.5);
	float r = length(p) + 0.18 * swell + 0.12 * sin(p.x * 6.0 + p.y * 4.5);
	float rim = 1.0 - smoothstep(1.25, 1.75, r - 0.18 * sin(phase));
	float crest = 1.0 - smoothstep(0.05, 0.23, abs(r - 2.35 - 0.35 * sin(phase)));
	float fade = 1.0 - smoothstep(0.24, 0.95, fwidth(r));
	ALBEDO = mix(vec3(0.87, 0.98, 1.0), vec3(0.35, 0.50, 0.62), fixture_light);
	ALBEDO *= predawn_fill(sky_light_mix.x);
	ALPHA = fade * (0.9 * rim + 0.72 * crest * smoothstep(-0.64, 0.5, swell));
	FOG = scenery_fog(VERTEX, elevation);
}
