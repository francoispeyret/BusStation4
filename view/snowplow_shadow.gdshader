shader_type spatial;
render_mode world_vertex_coords, unshaded, cull_disabled, depth_draw_never, fog_disabled;

#include "res://view/biomes/course_projection.gdshaderinc"

uniform float opacity = 1.0;

varying flat float contact;
varying vec2 ground;

void vertex() {
	// Même chaussée que les roues, y compris pendant le dérapage en roulis.
	vec3 truck = MODEL_MATRIX[3].xyz;
	// Revenir aux coordonnées de la caisse même lorsque le Flocon réduit sa largeur.
	vec3 across = MODEL_MATRIX[0].xyz;
	ground = vec2(dot(VERTEX - truck, across) / dot(across, across), dot(VERTEX - truck, MODEL_MATRIX[2].xyz));
	float height = truck.y + course_drop(truck, MAIN_CAM_INV_VIEW_MATRIX);
	contact = opacity * (1.0 - smoothstep(0.1, 2.8, height));
	VERTEX.y = 0.045 - course_drop(VERTEX, MAIN_CAM_INV_VIEW_MATRIX);
}

void fragment() {
	vec2 p = vec2(abs(ground.x), ground.y);
	float chassis = 1.0 - smoothstep(0.0, 2.1, length(max(abs(p) - vec2(2.9, 3.9), vec2(0.0))));
	float axle = min(abs(p.y + 2.68), min(abs(p.y - 1.10), abs(p.y - 3.39)));
	float wheel = 1.0 - smoothstep(0.25, 1.50, length(vec2(p.x - 3.135, axle)));
	ALBEDO = vec3(0.009, 0.02, 0.053);
	float distance_fade = 1.0 - smoothstep(56.0, 115.0, length(VERTEX));
	ALPHA = contact * (0.51 * chassis + 0.36 * wheel) * distance_fade;
}
