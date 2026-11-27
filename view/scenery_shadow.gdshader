shader_type spatial;
render_mode world_vertex_coords, cull_front, depth_draw_never, unshaded, fog_disabled, blend_premul_alpha;

#include "res://view/shadow_grain.gdshaderinc"

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform bool bend_with_terrain = true;
uniform float rocket_power = 0.0;
varying flat mat4 world_to_volume;
// Tolérance à l'arrondi d'une profondeur sur 24 bits.
const float DEPTH_EPSILON = 2e-7;

float bend(vec2 point, mat4 camera) {
	vec2 forward = normalize(-camera[2].xz);
	float beyond = max(0.0, dot(point - camera[3].xz, forward) - 24.0);
	return bend_with_terrain ? 0.00095 * beyond * beyond : 0.0;
}

void vertex() {
	world_to_volume = inverse(MODEL_MATRIX);
	VERTEX.y -= bend(VERTEX.xz, MAIN_CAM_INV_VIEW_MATRIX);
}

vec4 unproject(vec2 uv, float depth, mat4 inv_projection) {
	vec3 ndc = vec3(uv * 2.0 - 1.0, depth);
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		ndc.z = depth * 2.0 - 1.0;
	#endif
	return inv_projection * vec4(ndc, 1.0);
}

vec3 receiver_position(vec4 view, mat4 camera) {
	vec3 world = (camera * vec4(view.xyz / view.w, 1.0)).xyz;
	world.y += bend(world.xz, camera);
	return world;
}

struct BackgroundPlane {
	float depth;
	ivec2 offset;
};

float depth_slope(ivec2 pixel, ivec2 axis, ivec2 size, float depth, inout BackgroundPlane background) {
	ivec2 before = max(pixel - axis, ivec2(0));
	ivec2 after = min(pixel + axis, size - 1);
	float z_before = texelFetch(scene_depth, before, 0).r;
	float z_after = texelFetch(scene_depth, after, 0).r;
	float slope_before = depth - z_before;
	float slope_after = z_after - depth;
	bool use_after = before == pixel || (after != pixel && abs(slope_after) < abs(slope_before));
	// La profondeur projetée est affine sur un triangle. Au pied d'un tronc,
	// garder le côté dont la pente se prolonge jusqu'au pixel courant.
	if (abs(slope_after - slope_before) > DEPTH_EPSILON &&
			all(greaterThanEqual(before - axis, ivec2(0))) && all(lessThan(after + axis, size))) {
		float from_before = 2.0 * z_before - texelFetch(scene_depth, before - axis, 0).r;
		float from_after = 2.0 * z_after - texelFetch(scene_depth, after + axis, 0).r;
		float before_error = abs(from_before - depth);
		float after_error = abs(from_after - depth);
		if (abs(after_error - before_error) > DEPTH_EPSILON) {
			use_after = after_error < before_error;
		}
		if (from_before > 0.0 && from_before < background.depth - DEPTH_EPSILON) {
			background = BackgroundPlane(from_before, -axis);
		}
		if (from_after > 0.0 && from_after < background.depth - DEPTH_EPSILON) {
			background = BackgroundPlane(from_after, axis);
		}
	}
	return use_after ? slope_after : slope_before;
}

float shadow_coverage(vec2 uv, float depth, vec2 slope, vec2 texel, mat4 inv_projection, mat4 camera) {
	vec4 view = unproject(uv, depth, inv_projection);
	vec3 receiver = receiver_position(view, camera);
	vec3 local = (world_to_volume * vec4(receiver, 1.0)).xyz;
	vec2 footprint = 2.0 * abs(local.xz);
	float radius = max(0.90 * length(footprint), max(footprint.x, footprint.y));
	float coverage = (1.0 - smoothstep(0.12, 1.0, radius))
			* (1.0 - smoothstep(0.22, 0.50, abs(local.y)))
			* (1.0 - smoothstep(68.0, 104.0, -view.z / view.w));
	if (coverage == 0.0) {
		return 0.0;
	}
	vec4 next_x = unproject(uv + vec2(texel.x, 0.0), depth + slope.x, inv_projection);
	vec4 next_y = unproject(uv + vec2(0.0, texel.y), depth + slope.y, inv_projection);
	vec3 across = receiver_position(next_x, camera) - receiver;
	vec3 along = receiver_position(next_y, camera) - receiver;
	vec3 normal = cross(across, along);
	float up = abs(normal.y) * inversesqrt(max(dot(normal, normal), 1e-16));
	float pixel_span = 2.0 * texel.y * inv_projection[1][1] / view.w;
	float edge = max(length(across), length(along)) / pixel_span;
	return coverage * smoothstep(0.44, 0.76, up) * (1.0 - smoothstep(12.0, 24.0, edge));
}

void fragment() {
	float depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	if (rocket_power > 0.0) {
		// Éclairage local de la tuyère dans un rayon de 8 m, sur la surface visible.
		vec4 view = unproject(SCREEN_UV, depth, INV_PROJECTION_MATRIX);
		vec3 receiver = receiver_position(view, INV_VIEW_MATRIX);
		vec3 to_light = MODEL_MATRIX[3].xyz - receiver;
		float distance2 = max(dot(to_light, to_light), 0.04);
		float cutoff = max(1.0 - pow(distance2 / 64.0, 2.0), 0.0);
		vec3 normal = cross(dFdx(receiver), dFdy(receiver));
		normal *= sign(dot(normal, INV_VIEW_MATRIX[3].xyz - receiver)) * inversesqrt(max(dot(normal, normal), 1e-16));
		float diffuse = max(dot(normal, to_light) * inversesqrt(distance2), 0.0);
		float spill = diffuse * cutoff * cutoff * pow(distance2, -0.625);
		ALBEDO = vec3(1.0, 0.49, 0.16) * (rocket_power * spill);
		ALPHA = 0.0;
		DEPTH = 1.0; // La lueur additive éclaire directement la surface visible.
	} else {
		ivec2 size = textureSize(scene_depth, 0);
		ivec2 pixel = ivec2(SCREEN_UV * vec2(size));
		vec2 texel = 1.0 / vec2(size);
		BackgroundPlane background = BackgroundPlane(depth, ivec2(0));
		vec2 slope;
		slope.x = depth_slope(pixel, ivec2(1, 0), size, depth, background);
		slope.y = depth_slope(pixel, ivec2(0, 1), size, depth, background);
		float coverage = shadow_coverage(SCREEN_UV, depth, slope, texel, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
		float depth_limit = 1.0;
		if (coverage == 0.0 && background.offset != ivec2(0)) {
			// Un pixel MSAA peut contenir du sol même si sa profondeur lue est celle du tronc.
			ivec2 offset = background.offset;
			ivec2 neighbor = pixel + offset;
			ivec2 perpendicular = abs(offset.yx);
			float neighbor_depth = texelFetch(scene_depth, neighbor, 0).r;
			// Même avec le biais du sol, rester derrière toute la facette du premier plan.
			depth_limit = depth - abs(slope.x) - abs(slope.y) - DEPTH_EPSILON;
			depth = background.depth;
			float cross_slope = depth_slope(neighbor, perpendicular, size, neighbor_depth, background);
			slope = (neighbor_depth - depth) * vec2(offset) + cross_slope * vec2(perpendicular);
			coverage = shadow_coverage(SCREEN_UV, depth, slope, texel, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
		}
		// En Z inversé, avancer le plan d'un texel de pente couvre les échantillons du sol.
		// Le test de profondeur matériel garde les échantillons du tronc devant l'ombre.
		DEPTH = max(0.0, min(depth_limit, depth + abs(slope.x) + abs(slope.y) + DEPTH_EPSILON));
		ALBEDO = vec3(0.0);
		ALPHA = coverage * (0.32 + 0.16 * shadow_grain(SCREEN_UV));
	}
}
