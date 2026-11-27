shader_type spatial;
render_mode world_vertex_coords, cull_front, depth_test_disabled, depth_draw_never, unshaded, fog_disabled, blend_premul_alpha;

#include "res://view/shadow_grain.gdshaderinc"

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform bool bend_with_terrain = true;
uniform float rocket_power = 0.0;
varying flat mat4 world_to_volume;

float bend(vec2 point, mat4 camera) {
	vec2 forward = normalize(-camera[2].xz);
	float beyond = max(0.0, dot(point - camera[3].xz, forward) - 24.0);
	return bend_with_terrain ? 0.00095 * beyond * beyond : 0.0;
}

void vertex() {
	world_to_volume = inverse(MODEL_MATRIX);
	VERTEX.y -= bend(VERTEX.xz, MAIN_CAM_INV_VIEW_MATRIX);
}

float shadow_coverage(vec3 receiver, vec3 local, float view_depth, float pixel_span) {
	vec3 across = dFdx(receiver);
	vec3 along = dFdy(receiver);
	vec3 normal = cross(across, along);
	float up = abs(normal.y) * inversesqrt(max(dot(normal, normal), 1e-16));
	// Une discontinuité de profondeur appartient au contour d'un objet devant le sol.
	float edge = max(length(across), length(along)) / pixel_span;
	vec2 footprint = 2.0 * abs(local.xz);
	float radius = max(0.90 * length(footprint), max(footprint.x, footprint.y));
	float coverage = (1.0 - smoothstep(0.12, 1.0, radius))
			* (1.0 - smoothstep(0.22, 0.50, abs(local.y)))
			* smoothstep(0.44, 0.76, up) * (1.0 - smoothstep(12.0, 24.0, edge));
	float distance_fade = 1.0 - smoothstep(68.0, 104.0, view_depth);
	return coverage * distance_fade;
}

void fragment() {
	float depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
	#else
		vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
	#endif
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vec3 receiver = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).xyz;
	receiver.y += bend(receiver.xz, INV_VIEW_MATRIX);
	vec3 local = (world_to_volume * vec4(receiver, 1.0)).xyz;
	if (rocket_power > 0.0) {
		// Éclairage local de la tuyère dans un rayon de 8 m, sur la surface visible.
		vec3 to_light = MODEL_MATRIX[3].xyz - receiver;
		float distance2 = max(dot(to_light, to_light), 0.04);
		float cutoff = max(1.0 - pow(distance2 / 64.0, 2.0), 0.0);
		vec3 normal = cross(dFdx(receiver), dFdy(receiver));
		normal *= sign(dot(normal, INV_VIEW_MATRIX[3].xyz - receiver)) * inversesqrt(max(dot(normal, normal), 1e-16));
		float diffuse = max(dot(normal, to_light) * inversesqrt(distance2), 0.0);
		float spill = diffuse * cutoff * cutoff * pow(distance2, -0.625);
		ALBEDO = vec3(1.0, 0.49, 0.16) * (rocket_power * spill);
		ALPHA = 0.0;
	} else {
		float view_depth = -view.z / view.w;
		float pixel_span = 2.0 * view_depth / (VIEWPORT_SIZE.y * PROJECTION_MATRIX[1][1]);
		ALBEDO = vec3(0.0);
		ALPHA = shadow_coverage(receiver, local, view_depth, pixel_span) * (0.32 + 0.16 * shadow_grain(SCREEN_UV));
	}
}
