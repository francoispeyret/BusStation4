shader_type spatial;
render_mode world_vertex_coords, unshaded, cull_front, shadows_disabled, depth_draw_never;

#include "res://view/biomes/course_projection.gdshaderinc"
#include "res://view/paint_light.gdshaderinc"

global uniform float fixture_light;
global uniform float scenery_wind_time;
global uniform float course_paint_scroll;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform float waterline;
varying float strength;

void vertex() {
	// Renverser la pose puis couper chaque rayon à la surface du bassin.
	// La projection subit la même courbure que l'eau, après cette coupe.
	float level = MODEL_MATRIX[3].y + waterline;
	float h = max(0.0, VERTEX.y - level);
	vec3 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	float near_bank = max(0.01, eye.y - level);
	// Tasser les hauteurs pour garder le reflet rose dans sa cellule
	// lorsque le regard rase la digue.
	float image_height = h / (1.0 + 0.12 * h);
	vec2 hit = mix(VERTEX.xz, eye.xz, image_height / (near_bank + image_height));
	vec2 local = hit - MODEL_MATRIX[3].xz;
	strength = (1.0 - smoothstep(28.0, 35.0, length(local))) * smoothstep(0.0, 0.16, h);
	float phase = hit.y - course_paint_scroll;
	float wave = sin(6.7 * phase + 1.38 * hit.x + 2.1 * scenery_wind_time);
	wave += 0.43 * sin(13.71 * phase - 1.36 * scenery_wind_time);
	hit.x += 0.073 * wave * smoothstep(0.0, 3.0, h);
	VERTEX = vec3(hit.x, level + 0.023, hit.y);
	VERTEX.y -= course_drop(VERTEX, MAIN_CAM_INV_VIEW_MATRIX);
}

void fragment() {
	vec3 pink = texture(albedo_texture, UV).rgb;
	ALBEDO = mix(pink, pigment_rgb(vec3(0.30, 0.64, 0.75)), 0.20) * (1.0 - 0.59 * fixture_light);
	ALPHA = strength * 0.63;
	FOG = course_fog(VERTEX);
}
